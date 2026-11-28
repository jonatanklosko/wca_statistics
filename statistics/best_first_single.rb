require_relative "./abstract/best_first"

class BestFirstSingle < BestFirst
  def initialize
    super(:single)
    @note = "In other words, it's the best first time done when participating for the first time in the given event."
  end

  def query
    <<-SQL
      SELECT
        event_id,
        CONCAT('[', person.name, '](https://www.worldcubeassociation.org/persons/', person.wca_id, ')') person_link,
        ra.value
      FROM results
      JOIN persons person ON person.wca_id = person_id AND person.sub_id = 1
      JOIN competitions competition ON competition.id = competition_id
      JOIN round_types round_type ON round_type.id = round_type_id
      JOIN result_attempts ra ON ra.result_id = results.id AND ra.attempt_number = 1
      ORDER BY competition.start_date, round_type.rank
    SQL
  end
end
