# frozen_string_literal: true
module Shared
  module Services
    module ConditionFilters
      module Presenters
        class ItilModuleFields < Shared::Services::ConditionFilters::Presenters::Base
          def field_choices
            field.choices_hash(true)
          end

          def nested_field?
            field.dependent_field?
          end

          def nested_field_info(field_data)
            field_data[:nested_choices] = nested_choices
            field_data[:nested_levels] = field.nested_levels.map { |x| x[:name] }
            field_data[:nested_field_detailed_info] = populate_nested_field_sub_levels
            field_data
          end

          def customise_choices?
            field_type.to_sym == :custom_dropdown
          end

          def customised_choices
            @customised_choices ||= begin
              choices = field.picklist_values
              choices.each_with_object({}) { |c, hsh| hsh[c.display_id] = c.value }
            end
          end

          private

          def nested_choices
            build_choices(dependent_field_hash)
          end

          def dependent_field_hash
            field.api_nested_choice_display_id
          end

          def build_choices(fields, parent_ids = [], parent_values = [], choice_list = {})
            fields.each do |field|
              current_ids = parent_ids + [field[:id]]
              current_values = parent_values + [field[:value]]
              choice_list[current_ids.join(',')] = current_values.join(' > ')
              build_choices(field[:nested_options], current_ids, current_values, choice_list) if field[:nested_options].is_a?(Array) && field[:nested_options].any?
            end
            choice_list
          end

          def populate_nested_field_sub_levels
            level_choices_hsh = construct_nested_field_choice_map
            nested_levels = field.translated_nested_levels
            nested_field_data_arr = []

            idx = 0
            while idx < nested_levels.size
              nested_level = nested_levels[idx]
              choices_map = (idx == 0) ? level_choices_hsh[:level2] : level_choices_hsh[:level3]
              nested_field_data_arr << nested_field_data(nested_level, choices_map)
              idx += 1
            end
            nested_field_data_arr
          end

          def construct_nested_field_choice_map
            level_choices_hsh = { level2: {}, level3: {} }
            level1_choices.each do |c|
              c.sub_picklist_values.each do |sl|
                level_choices_hsh[:level2][sl.value] = sl.translated_value
                sl.item_picklist_values.each do |ipl|
                  level_choices_hsh[:level3][ipl.value] = ipl.translated_value
                end
              end
            end
            level_choices_hsh
          end

          def level1_choices
            field.category_field? ? @current_account.category_field_choices([:sub_picklist_values]) : field.send(:level1_choices)
          end

          def nested_field_data(nested_level, choices_map)
            field_info = {}
            field_info[:name] = nested_level[:name]
            field_info[:label] = nested_level[:label]
            field_info[:field_type] = 'custom_dropdown'
            field_info[:dom_type] = 'dropdown_blank'
            field_info[:ignore_action] = true
            field_info[:choices] = choices_map
            field_info
          end
        end
      end
    end
  end
end
