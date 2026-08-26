# frozen_string_literal: true
class ServiceBot::TemplateValues::ServiceItems
  include ServiceBot::TemplateValues::Common

  def initialize(params:)
    @params = params[:params]
    @result_items = params[:result_items]
  end

  def call
    values
  end

  private

  def values
    {
      feedback_controls: feedback_controls,
      excluded_item_ids: excluded_item_ids
    }
  end

  def feedback_controls
    {
      more_service_items: more_service_items?,
      search_on_portal: search_on_portal?,
      search_solution_articles: search_solution_articles?,
      ask_feedback: ask_feedback?
    }
  end

  def excluded_item_ids
    item_ids_from_freddy - result_item_ids + items_to_display_ids
  end

  def freddy_response
    @_freddy_response ||= @params[:responses][0]
  end

  def item_ids_from_freddy
    freddy_response[:intent_meta][:service_items].collect { |item| item[:id_at_source].to_i }
  end

  def result_item_ids
    @result_items.collect { |item| item[:id].to_i }
  end

  def items_to_display_ids
    @result_items[0, SUGGESTION_COUNT].collect { |item| item[:id].to_i }
  end

  def search_solution_articles?
    !hybrid_type? && level_one?
  end

  def more_service_items?
    @result_items.size > SUGGESTION_COUNT && level_one?
  end

  def search_on_portal?
    !level_one? || @result_items.size <= SUGGESTION_COUNT || hybrid_type?
  end
end
