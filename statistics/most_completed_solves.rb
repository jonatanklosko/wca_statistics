require_relative "../core/grouped_statistic"

class MostCompletedSolves < GroupedStatistic
  include Statistic::StreamingQuery

  def initialize
    @title = "Most completed solves"
    @table_header = { "" => :left, "Solves" => :right, "Attempts" => :right }
  end

  def query
    <<-SQL
      SELECT
        counts.completed_count,
        counts.dnfs_count,
        CONCAT('[', competition.cell_name, '](https://www.worldcubeassociation.org/competitions/', competition.id, ')') competition_link,
        CONCAT('[', person.name, '](https://www.worldcubeassociation.org/persons/', person.wca_id, ')') person_link,
        country.name country,
        continent.name continent,
        YEAR(competition.start_date) year,
        event.name event
      FROM (
        SELECT
          result_id,
          SUM(CASE WHEN value > 0 THEN 1 ELSE 0 END) completed_count,
          SUM(CASE WHEN value = -1 THEN 1 ELSE 0 END) dnfs_count
        FROM result_attempts
        GROUP BY result_id
      ) counts
      JOIN results result ON result.id = counts.result_id
      JOIN persons person ON person.wca_id = person_id AND sub_id = 1
      JOIN competitions competition ON competition.id = competition_id
      JOIN countries country ON country.id = competition.country_id
      JOIN continents continent ON continent.id = continent_id
      JOIN events event ON event.id = event_id
    SQL
  end

  def transform(query_results)
    fields = {
      "Competition" => "competition_link",
      "Person" => "person_link",
      "Country" => "country",
      "Continent" => "continent",
      "Year" => "year",
      "Event" => "event"
    }
    totals = fields.values.to_h { |field| [field, {}] }
    query_results.each do |row|
      completed = row["completed_count"]
      attempts = completed + row["dnfs_count"]
      totals.each do |field, groups|
        counts = groups[row[field]] ||= [0, 0]
        counts[0] += completed
        counts[1] += attempts
      end
    end

    fields.map do |group_name, field|
      rows = totals[field]
        .map { |value, (completed, attempts)| [value, completed, attempts] }
        .sort_by! { |group_value, completed_count, attempts_count| [-completed_count, attempts_count, group_value] }
        .first(20)
        .map! { |group_value, completed_count, attempts_count| [group_value, "**#{completed_count}**", attempts_count] }
      [group_name, rows]
    end
  end
end
