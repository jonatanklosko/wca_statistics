require_relative "../../core/grouped_statistic"
require_relative "../../core/events"
require_relative "../../core/solve_time"

class BestFirst < GroupedStatistic
  include Statistic::StreamingQuery

  def initialize(type)
    @type = type
    @title = "Best first #{type}"
    @table_header = { "First #{type}" => :right, "Person": :left }
  end

  def transform(query_results)
    first_by_event = Hash.new { |events, id| events[id] = {} }
    query_results.each do |row|
      first_by_event[row["event_id"]][row["person_link"]] ||= row["value"]
    end

    Events::ALL.map do |event_id, event_name|
      results = first_by_event[event_id]
        .select { |person, value| value > 0 }
        .sort_by { |person, value| value }
        .first(10)
        .map { |person, value| [SolveTime.new(event_id, @type, value).clock_format, person] }
      [event_name, results]
    end
  end
end
