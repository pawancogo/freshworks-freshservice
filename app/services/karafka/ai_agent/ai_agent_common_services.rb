# frozen_string_literal: true

module Karafka
  module AiAgent
    module AiAgentCommonServices
      def transform_ai_agent_model(properties, _associations)
        additional_properties = build_additional_properties(properties)
        base_attributes(properties, additional_properties).tap do |attrs|
          assign_optional_attributes!(attrs, properties)
        end
      end

      alias transform_ai_agent_create_model transform_ai_agent_model
      alias transform_ai_agent_update_model transform_ai_agent_model

      private

      STATUS_MAP = {
        'active' => :active,
        'inactive' => :inactive,
        'suspended' => :suspended,
        'disabled' => :disabled
      }.freeze

      USAGE_STATE_MAP = {
        'active' => :active,
        'suspended' => :suspended
      }.freeze

      def build_additional_properties(properties)
        additional_properties = (properties['additional_properties'] || {}).deep_dup
        %w[profile_url primary_language agent_variant_id].each do |key|
          merge_into_additional_properties(additional_properties, key, properties.key?(key) ? properties[key] : nil)
        end
        additional_properties
      end

      def base_attributes(properties, additional_properties)
        {
          account_id: account_id,
          agent_id: properties['agent_id'],
          name: properties['name'],
          status: map_status(properties['state']),
          usage_state: map_usage_state(properties['usage_state'] || properties['state']),
          additional_properties: additional_properties
        }
      end

      def assign_optional_attributes!(attributes, properties)
        attributes[:created_at] = properties['created_at'] if properties['created_at'].present?
        attributes[:updated_at] = properties['updated_at'] if properties['updated_at'].present?
        attributes[:agent_type] = properties['agent_type'].to_s.downcase.to_sym if properties['agent_type'].present?
      end

      def merge_into_additional_properties(additional_properties, key, value)
        return if !value.nil? && value.respond_to?(:empty?) && value.empty?

        additional_properties[key] = value
      end

      def map_status(state)
        STATUS_MAP[state.to_s.downcase] || :active
      end

      def map_usage_state(state)
        USAGE_STATE_MAP[state.to_s.downcase] || :active
      end
    end
  end
end
