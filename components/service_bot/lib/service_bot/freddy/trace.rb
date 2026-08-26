# frozen_string_literal: true

class ServiceBot::Freddy::Trace
  EXPIRY = 1.day.seconds.to_i

  DEFAULT_PROPERTY = 'active'
  PROPERTIES = %w(solutions_read_more_clicked click_raise_ticket ticket_created
    browse_service_catalog_clicked service_request_created click_place_request
    solution_suggestions_feedback search_item_on_portal search_item_to_freddy
    search_article_to_freddy search_article_on_portal why_not_helpful search_on_portal form_filling_validation_failure place_request_partial_form agent_live_help_clicked)

  def initialize(trace_id:)
    @trace_id = trace_id
    @key = "FREDDY_TRACE:#{@trace_id}"
    @value = nil
  end

  def init
    set_with_expiry(DEFAULT_PROPERTY)
  end

  def feedback_sent!(property)
    value && set_with_expiry(property)
  end

  def valid?(property)
    @trace_id && value.present? && traced_property?(property) && !feedback_sent_for?(property)
  end

  private

  def traced_property?(property)
    property.to_s.split(':')[0].in?(PROPERTIES)
  end

  def set_with_expiry(property)
    unset_value
    BaseRedis.sadd(@key, property, EXPIRY)
  end

  def unset_value
    @_value = nil
  end

  def feedback_sent_for?(property)
    value && BaseRedis.sismember?(@key, property)
  end

  def value
    @_value ||= BaseRedis.smembers(@key).presence
  end
end
