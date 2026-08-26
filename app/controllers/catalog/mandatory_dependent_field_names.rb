# frozen_string_literal: true
module Catalog
  class MandatoryDependentFieldNames
    def initialize(params:, field:)
      @params = params
      @field = field
    end

    def call
      dependent_field_names
    end

    private

    def dependent_field_names
      mandatory_names = [@field[:name]]
      nested_field_level2(mandatory_names) if @params && @params[@field[:name]]
      mandatory_names
    end

    def level_2_field_name
      @field[:nested_fields].find { |field| field[:level] == 2 }.dig(:name)
    end

    def level_3_field_name
      @field[:nested_fields].find { |field| field[:level] == 3 }.dig(:name)
    end

    def user_selected_level1_choice
      @_user_selected_level1_choice ||= @field[:nested_field_choices].select { |choice| choice.first == @params[@field[:name]] }.first&.third
    end

    def user_selected_level2_choice
      user_selected_level1_choice.select { |choice| choice.first == @params[level_2_field_name] }.first&.third
    end

    def nested_field_level2(mandatory_names)
      # choices are defined like this
      # [[category1, category1, [subcategory1, subcategory1, [[item1, item2]]]]], [category2, category2, [subcategory2, subcategory2, []]]]]
      return if user_selected_level1_choice.blank?
      mandatory_names << level_2_field_name
      nested_field_level3(mandatory_names) if @params[level_2_field_name]
    end

    def nested_field_level3(mandatory_names)
      return if user_selected_level2_choice.blank?
      mandatory_names << level_3_field_name
    end
  end
end
