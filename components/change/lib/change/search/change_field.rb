# frozen_string_literal: true
module Change
  module Search
    module ChangeField
      class << self
        ASSOCIATION_FIELD_TYPES = %w(default_change_type default_priority default_impact default_risk).freeze

        def update_association?(change_field)
          ASSOCIATION_FIELD_TYPES.include?(change_field.field_type) && change_field.model_changes&.key?(:field_options) && change_field.send(:changed_option_ids).present?
        end

        def fetch_changed_option_ids(change_field)
          changed_ids = []
          previous_agent_choices, current_agent_choices = fetch_agent_choices(change_field.model_changes[:field_options].first), fetch_agent_choices(change_field.model_changes[:field_options].last)
          change_field.choices.each do |choice|
            option_id = choice[1]
            changed_ids << option_id unless previous_agent_choices[option_id].eql?(current_agent_choices[option_id])
          end
          changed_ids
        end

        def fetch_custom_write_params(change_field)
          {
            attribute: change_field.field_type,
            value: change_field.send(:changed_option_ids).join('$'),
            conditions: { itil_changes: { change_field.field_type => ["itil_changes.#{change_field.name} IN (?)", change_field.send(:changed_option_ids)] } }
          }
        end

        private

        def fetch_agent_choices(options)
          return {} unless options.present? && (options = JSON.parse(options)) && options['choices'].present?
          options['choices'].each_with_object({}) { |i, hsh| hsh[i['option_id']] = i['value'] }
        end
      end
    end
  end
end
