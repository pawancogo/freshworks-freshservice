# frozen_string_literal: true
module Itil
  module FormFields
    module FormFieldConcernOverrides
      extend ActiveSupport::Concern

      FIELD_TYPES_WITH_CUSTOM_CHOICES = Set.new(%i[default_status custom_dropdown nested_field])

      included do
        def set_choices_api_name
          return unless _parent_form.api_name.present? && root_field.blank? && field_type.in?(FIELD_TYPES_WITH_CUSTOM_CHOICES)

          set_field_choices_api_name(self)
        end

        private

        def set_field_choices_api_name(level1)
          level2 = (level1.fields || []).first
          @choice_api_names = fetch_all_choice_api_name(level1)
          parent_api_name = level1.safe_send(:im_api_name) if level1.field_type != :default_status

          process_choices_with_dependents(
            level1.choices,
            parent_api_name,
            level2
          )

          @choice_api_names = nil
        end

        def process_choices_with_dependents(choices, parent_api_name, child_field)
          choices.each do |choice|
            assign_choice_api_name(choice, parent_api_name)
            next if choice.dependent_ids.blank?

            sub_choices = sub_picklist_values(child_field, choice.dependent_choice_ids)
            grandchild_field = child_field && (child_field.fields || []).first
            process_choices_with_dependents(sub_choices, choice.api_name, grandchild_field)
          end
        end

        def assign_choice_api_name(choice, parent_api_name)
          parent_api_name = "#{parent_api_name}#{::InstanceManagementConcerns::ApiNameGenerator::API_NAME_MODULE_SEPARATOR}" if parent_api_name.present?
          api_name = "#{parent_api_name}#{trim_api_name(self.class.api_name_formator(choice.value), length: 30)}"
          choice.api_name ||= generate_choice_api_name(api_name, 0)
        end

        # rubocop:disable Cop/CopDisableFinder, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        def fetch_all_choice_api_name(level1)
          level2 = (level1.fields || []).first
          level3 = level2 && (level2.fields || []).first

          api_names = (level1.choices || []).collect(&:api_name)
          api_names.concat((level2.choices || []).collect(&:api_name)) if level2.present?
          api_names.concat((level3.choices || []).collect(&:api_name)) if level3.present?

          api_names
        end
        # rubocop:enable Cop/CopDisableFinder, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

        def sub_picklist_values(field, dep_ids)
          field ? field.choices.select { |choice| choice.id.in?(dep_ids) } : []
        end
      end
    end
  end
end
