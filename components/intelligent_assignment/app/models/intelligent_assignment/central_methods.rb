# frozen_string_literal: true

module IntelligentAssignment
  module CentralMethods
    include Helpdesk::BaseLevelPolicy::CentralMethods

    def parse_model_changes(_changes)
      Sharding.run_on_replica do
        data = _changes.delete(:data)
        return _changes unless data
        if data.last.dig(:conditions).present?
          conditions_changes = fetch_condition(data)
          _changes.merge!(super(conditions_changes))
        end

        _changes[:assignment_config] = fetch_assignment_config(data)
        _changes[:requester_field_conditions] = extract_and_remove_requester_conditions(_changes[:conditions])
        _changes
      end
    end

    def fetch_condition(data)
      conditions = data.map { |item| item[:conditions] }
      { conditions: conditions }
    end

    def fetch_assignment_config(data)
      configs = data.map { |item| item[:assignment_config] || {} }
      all_keys = configs.flat_map(&:keys).uniq
      result = {}
      all_keys.each do |key|
        values = configs.map { |config| config[key] }
        result[key] = values if values.uniq.length > 1
      end
      result
    end

    # removes requester conditions from conditions and returns them in a separate hash
    def extract_and_remove_requester_conditions(conditions)
      return {} if conditions.blank?

      requester_fields = {}

      conditions.each do |key, value|
        next if key == :match_type

        requester_values, ticket_values = value.partition { |v| v[:evaluate_on] == 'requester' }

        requester_fields[key] = requester_values if requester_values.any?
        conditions[key] = ticket_values.any? ? ticket_values : nil
      end

      conditions.compact!
      requester_fields
    end
  end
end
