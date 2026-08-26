# frozen_string_literal: true

module ServiceBot
  module ComplexForm
    module IncidentSectionFieldsHelper
      def section_fields_dropdown_limit_exceeded?(section_field)
        section_field.sections.any? do |section|
          section.required_section_fields.any? { |field| dropdown_limit_exceeded?(field) }
        end
      end

      def section_fields_complex_field_present?(section_field)
        section_field.sections.any? do |section|
          section.required_section_fields.any? { |field| complex_field?(field) }
        end
      end

      def section_fields_size
        section_cf_array = []
        incident_fields.each do |field|
          next unless field.has_section?
          current_section_fields = []
          field.picklist_values.includes(section: [section_fields: [:base_field]]).each_with_object([]) do |choice|
            current_section_fields << dropdown_choice_section_fields_size(choice)
          end
          section_cf_array << current_section_fields.max
        end
        section_cf_array.sum
      end

      def dropdown_choice_section_fields_size(choice)
        return 0 if choice.section.blank?
        cf_size = 0
        choice.section.required_section_fields.each do |section_field|
          cf_size += section_field.field_type.eql?('nested_field') ? section_field.nested_ticket_fields.size + 1 : 1
        end
        cf_size
      end
    end
  end
end
