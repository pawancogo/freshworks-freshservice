# frozen_string_literal: true
module Freddy
  class TicketFieldSuggesterFieldParser
    FIELD_KEY_VALUE_MAPPING = {
      priority: TicketConstants::PRIORITY_KEYS_BY_NAME,
      impact: TicketConstants::IMPACT_KEYS_BY_NAME,
      urgency: TicketConstants::URGENCY_KEYS_BY_NAME
  }.with_indifferent_access

    def initialize(params:)
      predicted_field = params[:predicted_field]
      @field_name = predicted_field[:name]
      @field_value = predicted_field[:value]&.downcase
      @actual_field_value = predicted_field[:value]
      @actual_field_name = predicted_field[:actual_name]
      @ticket = params[:ticket]
    end

    def value
      return unless valid?
      formatted_value
    end

    private

    def valid?
      @field_value.present? && valid_predicted_field? && valid_value?
    end

    def formatted_value
      return @actual_field_value unless FIELD_KEY_VALUE_MAPPING[@field_name]
      FIELD_KEY_VALUE_MAPPING[@field_name][@field_value]
    end

    def valid_value?
      case @field_name
      when "priority"
        valid_priority?
      when "impact"
        valid_impact?
      when "urgency"
        valid_urgency?
      else
        true
      end
    end
    # Check if the predicted field is configured in TFS settings page
    def valid_predicted_field?
      Config.ml_tfs_config[:fields].include?(@field_name) || valid_nested_field?
    end

    def valid_nested_field?
      # For nested fields, if the level 1 field is enabled, suggest the prediction
      Config.ml_tfs_config[:fields].include?(Ticket::ApiTicketHelper.display_name(root_nested_field))
    end

    def root_nested_field
      Account.current.nested_ticket_fields.find_by(name: @actual_field_name)&.ticket_field&.name.to_s
    end

    def valid_priority?
      TicketConstants::PRIORITY_KEYS_BY_NAME[@field_value].present? && !(Account.current.features_included?(:priority_matrix) && Account.current.priority_matrix&.enabled?)
    end

    def valid_impact?
      TicketConstants::IMPACT_KEYS_BY_NAME[@field_value].present? && !(Account.current.features_included?(:auto_ticket_impact_switch) && @ticket.cmdb_requests.exists?)
    end

    def valid_urgency?
      TicketConstants::URGENCY_KEYS_BY_NAME[@field_value].present?
    end
  end
end
