# frozen_string_literal: true

module ItilBusinessRule
  module Executor
    module ConditionEvaluator
      class Base
        attr_reader :current_state, :field_states, :options

        def initialize(current_state, field_states, user_states, options)
          @current_state = current_state
          @field_states = field_states
          @user_states = user_states
          @options = options
        end

        USER_LIST = %(current_user).freeze

        def run_rules(rules)
          rules.each do |rule|
            if process_condition_block(rule)
              Rails.logger.debug "== Business Rules: Executing Actions: Validation=#{rule[:validation]}, == #{rule[:action]['action']} =="
              process_action_block(rule)
            elsif rule[:reverse]
              Rails.logger.debug "== Business Rules: Executing Reversal: Validation=#{rule[:validation]}, == #{rule[:action]['action']} =="
              process_actions(rule[:action]['action'], true) unless rule[:validation]
            end
          end
        end

        private

        def process_condition_block(rule)
          any_or_all, condition_list = get_conditions(rule)
          return true if condition_list.blank?
          Rails.logger.debug "== Business Rules: Evaluating Condition : #{any_or_all} == #{condition_list} =="
          nested_condition = Va::HashBasedNestedConditionEvaluator.new(current_state, any_or_all.to_sym)
          nested_condition.process_block(condition_list)
        end

        def process_action_block(rule)
          action_block = rule[:action]['action']
          # Pass validation error_type to action evaluator (message in field_display_name); action evaluator returns these in errors
          if rule[:validation]
            (field_states[:__validation_errors] ||= []) << validation_error_entry(action_block)
            return
          end
          process_actions(action_block)
        end

        def validation_error_entry(action_block)
          field_display_name = Array(action_block&.dig(0, 'name')).first.to_s.gsub(/'/, '&#39;')
          { error_type: :validation, field_display_name: field_display_name, field_label: nil, disabled_br_action: false }
        end

        def process_actions(action_list, reversal = false)
          current_action = ::Itil::ApiProblemConstants::MOVE_WS_ACTIONS.include?(@options[:current_action]) ? ::BusinessRules::Constants::MOVE_FORM_ACTION : ::BusinessRules::Constants::DEFAULT_FORM_ACTION
          action_list.each do |action|
            field_names = alter_field_names(action['name'])
            property = action['property'].to_sym

            field_names.each do |field_name|
              next if skip_field?(field_name, action, current_action)

              process_single_action(field_name, property, action, reversal)
            end
          end
        end

        def field_valid_for_action?(field_name, action, current_action)
          # skip action in following conditions
          # if execute_on is move and action is move and field is not in move fields
          # execute_on is default and action is move and field is not in move fields

          # execute_on is default and action is edit and move form fields
          # execute_on is move and action is edit and move form fields
          return current_action == ItilBusinessRule::Constants::MOVE_FORM_ACTION if field_name == ItilBusinessRule::Constants::MOVE_ENTITY_WS_FIELD

          allowed_actions = action.dig('execute_on', field_name) || [ItilBusinessRule::Constants::DEFAULT_FORM_ACTION]
          allowed_actions.include?(current_action)
        end

        def get_conditions(rule)
          # rule[:condition] is a Hash like { "all" => [...] } or { "any" => [...] }
          any_or_all, condition_list = rule[:condition].to_a.first
          [any_or_all, condition_list]
        end

        def alter_field_names(field_names)
          field_names
        end

        def skip_field?(field_name, action = nil, current_action = nil)
          action && current_action && !field_valid_for_action?(field_name, action, current_action)
        end

        def process_single_action(field_name, property, action, reversal)
          field_hash = get_field_hash(field_name)
          case property
          when :enable
            field_hash[:editable] = true ^ reversal
          when :disable
            field_hash[:editable] = false ^ reversal
          when :mandate
            field_hash[:mandatory] = true ^ reversal
          when :unmandate
            field_hash[:mandatory] = false ^ reversal
          when :populate
            handle_populate_action(field_hash, action, reversal)
          when :remove
            handle_remove_action(field_hash, action, reversal)
          end
        end

        def get_field_hash(field_name)
          field_states[field_name] ||= {}
        end

        def handle_populate_action(field_hash, action, reversal)
          field_hash[:populate] = true ^ reversal
          return unless field_hash[:populate]

          field_hash[:remove] = false
          field_hash[:remove_values] = nil
          field_hash[:populate_values] = action['values'].filter_map { |v| v.is_a?(Hash) ? v['display_id'] : v }.uniq
          populate_child_field_hash(action, reversal)
        end

        def populate_child_field_hash(action, reversal)
          child_action = {}
          child_action['values'] = []
          return if action['nested_levels'].blank?

          child_action['name'] = [action['nested_levels'][0]]
          child_action['property'] = action['property']
          child_action['nested_levels'] = [action['nested_levels'][1]] if action['nested_levels'][1].present?
          action['values'].each { |a| child_action['values'] = child_action['values'] + (a['nested_options'] || []) }
          handle_populate_action(get_field_hash(action['nested_levels'][0]), child_action, reversal)
        end

        def handle_remove_action(field_hash, action, reversal)
          field_hash[:remove] = true ^ reversal
          return unless field_hash[:remove]

          field_hash[:remove_values] = action['values'].filter_map { |v| v.is_a?(Hash) ? v[:display_id] : v }.uniq
          populate_child_field_hash(action, reversal)
        end
      end
    end
  end
end
