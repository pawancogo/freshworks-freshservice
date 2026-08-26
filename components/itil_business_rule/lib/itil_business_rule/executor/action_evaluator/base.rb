# frozen_string_literal: true

module ItilBusinessRule
  module Executor
    module ActionEvaluator
      class Base
        attr_reader :saved_state, :current_state, :field_states, :options, :errors

        def initialize(saved_state, current_state, field_states, options)
          @saved_state = saved_state.deep_symbolize_keys
          @current_state = current_state.deep_symbolize_keys
          @field_states = field_states.deep_symbolize_keys
          @options = options
          @errors = []
        end

        def execute
          merge_validation_errors_from_condition
          field_states.each do |field_name, field_hash|
            validate_field(field_name, field_hash)
          end
          validation_response
        end

        def validate_field(field_name, field_state)
          return unless should_validate?(field_name, field_state)
          value = get_field_value(field_name, false)
          validate_field_rules(field_name, field_state, value)
        end

        protected

        def should_validate?(field_name, field_state)
          true
        end

        def get_field_value(field_name, fetch_saved_value)
          return field_states.dig(field_name, :default_value) if field_name.to_s == ItilBusinessRule::Constants::MOVE_ENTITY_WS_FIELD
          return current_state[field_name] unless fetch_saved_value
          saved_state[field_name]
          # value = assets_value(field_name) if field_name.eql?('config_item_ids')
        end

        def validate_field_rules(field_name, field_state, value)
          validate_mandatory(field_name, field_state, value)
          validate_editable(field_name, field_state, value)
          validate_populated_values(field_name, field_state, value)
          validate_removed_values(field_name, field_state, value)
        end

        def validate_mandatory(field_name, field_state, value)
          return if field_state[:editable] == false
          return unless field_state[:mandatory] && value_blank?(field_name, value, field_state)

          add_error(:mandatory, field_state)
        end

        def validate_editable(field_name, field_state, value)
          return unless field_state[:editable] == false

          if action_based_br_validation?(field_name.to_s)
            add_error(:disabled, field_state)
          elsif action_based_field?(field_name)
            return unless action_based_validation?(field_name)
            add_error(:disabled, field_state)
          elsif value_changed?(field_name, field_state, value)
            add_error(:disabled, field_state)
          end
        end

        def validate_populated_values(field_name, field_state, value)
          return unless field_state[:populate] && !valid_populated_value?(field_name, value, field_state[:populate_values], field_state)

          add_error(:invalid, field_state)
        end

        def validate_removed_values(field_name, field_state, value)
          return unless field_state[:remove] && valid_populated_value?(field_name, value, field_state[:remove_values], field_state)

          add_error(:invalid, field_state)
        end

        def value_blank?(field_name, value, field_state = nil)
          return value.blank? if value.is_a?(Array)
          return checkbox_value_blank?(value) if field_state && field_state[:field_type].to_s == 'custom_checkbox'

          value.nil? || value.to_s.empty?
        end

        def value_changed?(field_name, field_state, curr_val)
          if @options[:form_type] == :edit_form
            saved_val = get_field_value(field_name, true)
            return false if (curr_val.blank? && saved_val.blank?) || ((field_state[:field_type] == 'custom_decimal') ? (curr_val.to_f == saved_val.to_f) : (curr_val == saved_val))

            saved_val, curr_val = compute_disabled_values(saved_val, curr_val, field_name, field_state)
            return (saved_val - curr_val).present? || (curr_val - saved_val).present? if field_name.eql?(:config_item_ids)

            saved_val != curr_val
          else
            curr_val != field_state[:default_value]
          end
        end

        def valid_populated_value?(field_name, value, allowed_values, field_state)
          return handle_blank_value(field_state) if value.blank?
          allowed_values.include?(field_state[:action_value])
        end

        def handle_blank_value(field_state)
          field_state[:populate].presence
        end

        def action_based_br_validation?(field_name)
          field_name == ::BusinessRules::Constants::MOVE_ENTITY_WS_FIELD && ::Itil::ApiProblemConstants::MOVE_WS_ACTIONS.include?(@options[:current_action])
        end

        def add_error(type, field_state)
          field_state[:display_name] = field_state[:label] if field_state[:disabled_br_action]
          @errors << {
            error_type: type,
            field_display_name: field_state[:display_name],
            field_label: field_state[:label],
            disabled_br_action: !!field_state[:disabled_br_action]
          }
        end

        # Validation errors passed from condition evaluator; use add_error like v1 so they are accumulated the same way
        def merge_validation_errors_from_condition
          validation_errors = field_states.delete(:__validation_errors)
          Array(validation_errors).each do |entry|
            add_error(:validation, display_name: entry[:field_display_name], label: entry[:field_label], disabled_br_action: entry[:disabled_br_action])
          end
        end

        def validation_response
          {
            computed_state: current_state,
            field_states: field_states,
            errors: errors
          }
        end

        def compute_disabled_values(saved_val, curr_val, field_name, field_state)
          if field_name.eql?(:config_item_ids)
            return saved_val, curr_val
          elsif field_state[:field_type].eql?('custom_checkbox')
            saved_val = saved_val ? '1' : '0'
          elsif %w[custom_number custom_decimal].include?(field_state[:field_type])
            saved_val = saved_val.to_s
          elsif field_state[:field_type].eql?('custom_date')
            saved_val = saved_val.to_date if saved_val.present?
            curr_val = curr_val.to_date if curr_val.present?
          end
          [saved_val, curr_val]
        end

        def checkbox_value_blank?(value)
          value.to_s == '0' || value.to_s == 'false'
        end

        def action_based_field?(field_name)
          return false if options[:br_action_explicit_verify].blank?
          return true if options[:explicit_br_actions].blank?

          options[:explicit_br_actions].include?(options[:br_action_explicit_verify])
        end

        def action_based_validation?(field_name)
          options[:br_action_explicit_verify].eql?(field_name.to_s)
        end
      end
    end
  end
end
