# frozen_string_literal: true

module Support
  class TicketMandatoryFieldNames
    def initialize(params:, field:)
      @params = params
      @field = field
    end

    def call
      if @field.has_sections?
        names_from_section
      elsif @field.required_in_portal? && !@field.section_field?
        @field.name
      end
    end

    private

    def user_selection
      @params[@field[:name]]
    end

    def names_from_section
      mandatory_names = @field.required_in_portal? ? [@field[:name]] : []
      mandatory_names += mandatory_fields_from_selected_section
      mandatory_names
    end

    def mandatory_fields_from_selected_section
      return [] unless user_selected_section
      user_selected_section.section_fields.map do |section_field|
        base_field = section_field.base_field
        base_field.name if base_field.required_in_portal?
      end
    end

    def user_selected_section
      @_user_selected_section ||= @field.sections.find do |section|
        section.section_picklist_mappings.any? do |mapping|
          mapping.ticket_picklist_value.value.eql?(user_selection) && mapping.section_id.eql?(section.id)
        end
      end
    end
  end
end
