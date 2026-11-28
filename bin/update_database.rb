#!/usr/bin/env ruby

require 'tmpdir'
require 'open3'
require 'time'
require_relative 'helpers'
require_relative '../core/database'

$stdout.sync = true

# Leave the stream at the start of the next table.
def read_section(dump)
  dump.each_line do |line|
    return $1 if line =~ /\A-- Table structure for table `([^`]+)`/
    yield line
  end
  nil
end

def load_table(dump, mysql, indexes)
  read_section(dump) do |line|
    if line.start_with?('CREATE TABLE ')
      columns = [line]
      dump.each_line do |definition|
        # Add foreign keys with their indexes so MySQL does not build an index during the load.
        if definition.start_with?('  KEY ', '  UNIQUE KEY ', '  CONSTRAINT ')
          indexes << "ADD #{definition.strip.delete_suffix(',')}"
        elsif definition.start_with?(')')
          mysql.write(columns.join.sub(/,\s*\z/, "\n"), definition)
          break
        else
          columns << definition
        end
      end
    else
      mysql.write(line)
    end
  end
end

Dir.mktmpdir do |dir|
  archive = File.join(dir, 'wca-developer-database-dump.zip')
  filename = 'wca-developer-database-dump.sql'
  url = "https://www.worldcubeassociation.org/wst/#{File.basename(archive)}"
  config = Database::DATABASE_CONFIG
  database = config.fetch('database')
  mysql = [{ 'MYSQL_PWD' => config['password'] }, 'mysql', "--user=#{config.fetch('username')}"]

  Helpers.timed_task("Downloading #{url}") { system('wget', '-q', '-O', archive, url, exception: true) }
  listing, status = Open3.capture2('unzip', '-Z', '-T', archive, filename)
  raise 'Cannot read export timestamp' unless status.success?
  timestamp = Time.strptime(listing[/\b\d{8}\.\d{6}\b/], '%Y%m%d.%H%M%S').iso8601

  system(*mysql, '-e', "DROP DATABASE IF EXISTS `#{database}`; CREATE DATABASE `#{database}`", exception: true)
  mysql << database
  missing = Database::REQUIRED_TABLES.dup
  IO.popen(['unzip', '-p', archive, filename], 'rb') do |dump|
    header = +''.b
    table = read_section(dump) do |line|
      # MySQL does not support the MariaDB sandbox command.
      header << line unless line.start_with?('/*!999999\\-')
    end
    while table
      unless missing.delete(table)
        table = read_section(dump) { }
        next
      end

      indexes = []
      next_table = nil
      Helpers.timed_task("Loading #{table}") do
        IO.popen(mysql, 'wb') do |input|
          input.write(header)
          next_table = load_table(dump, input, indexes)
        end
        raise "MySQL failed while loading #{table}" unless $?.success?
      end
      unless indexes.empty?
        Helpers.timed_task("Building indexes on #{table}") do
          system(*mysql, '-e', "SET foreign_key_checks=0; ALTER TABLE `#{table}` #{indexes.join(', ')}", exception: true)
        end
      end
      table = next_table
    end
  end
  raise 'Cannot read the SQL dump' unless $?.success?
  raise "Missing tables: #{missing.join(', ')}" unless missing.empty?

  system(*mysql, '-e', <<~SQL, exception: true)
    CREATE TABLE wca_statistics_metadata (field varchar(255), value varchar(255));
    INSERT INTO wca_statistics_metadata VALUES ('export_timestamp', '#{timestamp}');
  SQL
end
