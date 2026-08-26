# frozen_string_literal: true

module Freddy
  module Tfs
    class PredictionParser
      FIELD_KEY_VALUE_MAPPING = {
        priority: TicketConstants::PRIORITY_KEYS_BY_NAME,
        impact: TicketConstants::IMPACT_KEYS_BY_NAME,
        urgency: TicketConstants::URGENCY_KEYS_BY_NAME
      }.with_indifferent_access.freeze

      VALIDATORS = {
        'priority' => :valid_priority?,
        'impact' => :valid_impact?,
        'urgency' => :valid_urgency?
      }.with_indifferent_access.freeze

      def initialize(ticket:, predictions:, account: Account.current)
        @ticket = ticket
        @predictions = predictions
        @account = account
      end

      def call
        @predictions.each_with_object({}) do |prediction, output|
          field_name = normalized_field_name(prediction['name'])
          value = prediction['value']

          next if value.blank?
          next unless valid_value?(field_name, value)

          parsed_value = formatted_value(field_name, value)
          next if parsed_value.blank?

          output[field_name] = parsed_value.to_s
        end
      end

      private

      def normalized_field_name(name)
        (name == 'group') ? 'group_id' : name
      end

      def formatted_value(field_name, value)
        mapping = FIELD_KEY_VALUE_MAPPING[field_name]
        return value unless mapping
        mapping[value.to_s.downcase]
      end

      def valid_value?(field_name, value)
        method_name = VALIDATORS[field_name]
        method_name ? send(method_name, value) : true
      end

      def valid_priority?(value)
        TicketConstants::PRIORITY_KEYS_BY_NAME[value.to_s.downcase].present? && !(@account.features_included?(:priority_matrix) && @account.priority_matrix&.enabled?)
      end

      def valid_impact?(value)
        TicketConstants::IMPACT_KEYS_BY_NAME[value.to_s.downcase].present? && !(@account.features_included?(:auto_ticket_impact_switch) && @ticket.cmdb_requests.exists?)
      end

      def valid_urgency?(value)
        TicketConstants::URGENCY_KEYS_BY_NAME[value.to_s.downcase].present?
      end
    end
  end
end
