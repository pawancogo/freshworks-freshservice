# frozen_string_literal: true
module Catalog
  class MandatorySectionFieldNames
    def initialize(params:, field:)
      @params = params
      @field = field
    end

    def call
      names_from_selected_section
    end

    private

    def names_from_selected_section
      return [] if user_selected_section.blank?
      user_selected_section[:fields].map { |field| dependent?(field) ? dependent_field_names(field) : field_name_if_mandatory(field) }.compact
    end

    def user_selected_section
      @user_selected_section ||= @field[:sections].find { |section| section[:name] == @params[@field[:name]] } if @params && @params[@field[:name]]
    end

    def dependent_field_names(field)
      Catalog::MandatoryDependentFieldNames.new(params: @params, field: field).call if field[:required]
    end

    def field_name_if_mandatory(field)
      field[:required] ? field[:name] : []
    end

    def dependent?(field)
      field[:field_type].eql?('nested_field')
    end
  end
end
