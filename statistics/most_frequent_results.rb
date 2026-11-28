require_relative "../core/grouped_statistic"
require_relative "../core/events"
require_relative "../core/solve_time"

class MostFrequentResults < GroupedStatistic
  include Statistic::StreamingQuery

  def initialize
    @title = "Most frequent results"
    @table_header = { "Count" => :right, "Result" => :right }
  end

  def query
    <<-SQL
      SELECT
        event_id,
        ra.value
      FROM results
      JOIN result_attempts ra ON ra.result_id = results.id
      WHERE event_id != '333mbo'
    SQL
  end

  def transform(query_results)
    counts = Hash.new { |events, id| events[id] = Hash.new(0) }
    query_results.each do |row|
      counts[row["event_id"]][row["value"]] += 1 if row["value"] > 0
    end

    Events::ALL.map do |event_id, event_name|
      results = counts[event_id].sort_by { |value, count| -count }.first(10).map do |value, count|
        [count, SolveTime.new(event_id, :single, value).clock_format]
      end
      [event_name, results]
    end
  end
end
