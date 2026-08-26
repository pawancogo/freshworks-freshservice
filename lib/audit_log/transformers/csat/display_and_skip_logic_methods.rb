# frozen_string_literal: true
module AuditLog
  module Transformers
    module Csat
      module DisplayAndSkipLogicMethods
        def process_display_logic_crud(ques_name, ques_changes, question_changes)
          return unless ques_changes.keys.any? { |key| key.to_s.include?('display_logic') }
          humanize_display_logic_changes = []

          prev_display_logic = prev_block_hash(ques_name)[:display_logic].present?
          current_display_logic = block_hash(ques_name)[:display_logic].present?
          if prev_display_logic && current_display_logic
            humanize_display_logic_changes << Array.wrap(translate('update.display_logic.modified'))
          elsif prev_display_logic
            humanize_display_logic_changes << Array.wrap(translate('update.display_logic.removed'))
          else
            humanize_display_logic_changes << Array.wrap(translate('update.display_logic.added'))
          end
          question_changes << humanize_display_logic_changes
        end

        def process_skip_logic_crud(ques_changes, question_changes)
          relevant_skip_logic_keys = ques_changes.keys.select { |key| key.to_s.include?('skip_logic') }
          return if relevant_skip_logic_keys.empty?
          humanize_skip_logic_changes = []

          relevant_skip_logic_keys.each do |key, _value|
            case key.to_s
            when /^added_skip_logic/
              humanize_skip_logic_changes << Array.wrap(translate('update.skip_logic.added'))
            when /^deleted_skip_logic/
              humanize_skip_logic_changes << Array.wrap(translate('update.skip_logic.removed'))
            else
              humanize_skip_logic_changes << Array.wrap(translate('update.skip_logic.modified'))
            end
          end
          question_changes << humanize_skip_logic_changes
        end

        # def process_display_logic_changes(ques_changes, question_changes)
        #   return unless ques_changes.keys.any? { |key| key.to_s.include?('display_logic') }
        #   humanize_display_logic_changes = []

        #   humanize_display_logic_changes << Array.wrap(translate('update.display_logic.name'))

        #   ques_changes.each do |key, value|
        #     case key.to_s
        #     when /^added_display_logic/
        #       process_display_logic(:create, value[1], humanize_display_logic_changes)
        #     when /^deleted_display_logic/
        #       process_display_logic(:delete, value[0], humanize_display_logic_changes)
        #     when 'display_logic'
        #       process_update_display_logic(value, humanize_display_logic_changes)
        #     end
        #   end
        #   question_changes << humanize_display_logic_changes
        # end

        # def process_display_logic_while_question_create(display_logics, question_changes)
        #   humanize_display_logic_changes = []
        #   humanize_display_logic_changes << Array.wrap(translate('update.display_logic.name'))
        #   display_logics.each do |display_logic|
        #     process_display_logic(:create, display_logic, humanize_display_logic_changes, nil)
        #   end
        #   question_changes << humanize_display_logic_changes
        # end

        # def process_display_logic(action, display_logic, humanize_display_logic_changes, index = (action == :create) ? 1 : 0)
        #   display_type = index ? (display_logic[:display_type][1] && display_logic[:display_type][index]) : display_logic[:display_type]
        #   humanize_display_logic_changes << Array.wrap(t('set_attribute', attribute_name: ::Csat::Constants::DISPLAY_TYPE, attribute_val: display_type.capitalize)) if display_type

        #   # Fetch relevant details for individual logic
        #   question_name = fetch_based_on_question_name(display_logic, index)
        #   question_hash = find_question_by_name(question_name)
        #   field = build_field_name(question_hash[:text], fetch_sub_type(display_logic, index))
        #   operator = fetch_operator(display_logic, index)
        #   values = fetch_values(display_logic, question_hash, index)

        #   translation_key = logic_with_operator?(operator) ? "update.display_logic.#{action}.without_value" : "update.display_logic.#{action}.with_value"
        #   humanize_display_logic_changes << Array.wrap(translate(translation_key, { label: field, operator: format_operator(operator), value: values }.compact))
        # end

        # def process_update_display_logic(display_changes, humanize_display_logic_changes)
        #   display_changes.each do |display_change|
        #     old_values = fetch_display_values(display_change, 0)
        #     new_values = fetch_display_values(display_change, 1)
        #     humanize_display_logic_changes << Array.wrap(translate('update.identifier', name: ::Csat::Constants::DISPLAY_TYPE, old_val: display_change[:display_type][0].capitalize, new_val: display_change[:display_type][1].capitalize )) if display_change[:display_type].is_a?(Array)
        #     next if old_values == new_values
        #     translation_key = determine_translation_key(display_change)
        #     humanize_display_logic_changes << Array.wrap(translate(translation_key, { old_label: old_values[:field], old_operator: old_values[:operator], old_value: old_values[:values], new_label: new_values[:field], new_operator: new_values[:operator], new_value: new_values[:values] }.compact))
        #   end
        # end

        # def fetch_display_values(display_change, index)
        #   question_hash = find_question_by_name(fetch_based_on_question_name(display_change, display_change[:based_on_question_name].is_a?(Array) ? index : nil))
        #   field = build_field_name(question_hash[:text], fetch_sub_type(display_change, display_change[:sub_type].is_a?(Array) ? index : nil))
        #   values = fetch_values(display_change, question_hash, index)
        #   operator = format_operator(fetch_operator(display_change, display_change[:operator].is_a?(Array) ? index : nil))
        #   { field: field, values: values, operator: operator }
        # end

        # def determine_translation_key(display_change)
        #   if display_change[:operator].is_a?(String)
        #     logic_with_operator?(display_change[:operator]) ? 'update.display_logic.update.without_value' : 'update.display_logic.update.with_value'
        #   else
        #     operator_conditions(display_change[:operator])
        #   end
        # end

        # def operator_conditions(operators)
        #   if logic_with_operator?(operators[0]) && logic_with_operator?(operators[1])
        #     'update.display_logic.update.without_value'
        #   elsif logic_with_operator?(operators[0]) && !logic_with_operator?(operators[1])
        #     'update.display_logic.update.without_value_to_with_value'
        #   elsif !logic_with_operator?(operators[0]) && logic_with_operator?(operators[1])
        #     'update.display_logic.update.with_value_to_without_value'
        #   else
        #     'update.display_logic.update.with_value'
        #   end
        # end

        # def logic_with_operator?(operator)
        #   %w[IS_EMPTY IS_NOT_EMPTY EMPTY NOT_EMPTY].include?(operator)
        # end

        # def build_field_name(text, sub_type)
        #   sub_type ? "#{text} #{sub_type.downcase.gsub('_', ' ')}" : text
        # end

        # def format_operator(operator)
        #   operator.downcase.gsub('_', ' ')
        # end

        # def fetch_based_on_question_name(display_logic, index)
        #   index.nil? ? display_logic[:based_on_question_name] : display_logic[:based_on_question_name][index]
        # end

        # def fetch_sub_type(display_logic, index)
        #   index.nil? ? display_logic[:sub_type] : display_logic[:sub_type]&.[](index)
        # end

        # def fetch_operator(display_logic, index)
        #   index.nil? ? display_logic[:operator] : display_logic[:operator][index]
        # end

        # def fetch_values(display_logic, question_hash, index)
        #   return unless display_logic[:expected_value]
        #   values = display_logic[:expected_value]
        #   is_single_value = values.size == 1
        #   question_type = question_hash[:type_info][:question_type]

        #   return fetch_mcq_values(values, question_hash, index, is_single_value) if mcq_question?(question_type)
        #   fetch_text_values(values, index, is_single_value)
        # end

        # def mcq_question?(question_type)
        #   %w[DROPDOWN MULTI_SELECT].include?(question_type)
        # end

        # def fetch_mcq_values(values, question_hash, index, is_single_value)
        #   if index
        #     (is_single_value || values[1].is_a?(String)) ? fetch_choice_value(question_hash, values) : fetch_choice_value(question_hash, values[index])
        #   else
        #     fetch_choice_value(question_hash, values)
        #   end
        # end

        # def fetch_text_values(values, index, is_single_value)
        #   if index
        #     (is_single_value || values[1].is_a?(String)) ? values.join(', ') : values[index]&.join(', ')
        #   else
        #     values.join(', ')
        #   end
        # end

        # def fetch_choice_value(question_hash, choice_ids)
        #   return unless choice_ids
        #   choice_ids.map do |choice_id|
        #     question_hash[:choices].find { |choice| choice[:id] == choice_id }.dig(:value)
        #   end.compact.join(', ')
        # end
      end
    end
  end
end
