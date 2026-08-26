# frozen_string_literal: true
module Catalog
  class MandatoryItemFieldsPresent
    def initialize(params:, item:)
      @params = params
      @item = item
    end

    def call
      mandatory_fields_present? && mandatory_fields_have_values?
    end

    private

    def mandatory_fields_present?
      (item_mandatory_field_names - processed_user_passed_fields.keys).empty?
    end

    def mandatory_fields_have_values?
      processed_user_passed_fields.slice(*item_mandatory_field_names).values.all?(&:present?)
    end

    def item_mandatory_field_names
      @_item_mandatory_field_names ||= @item.custom_field_as_json_v2(_options = { exclude_content_field: true }).map { |field| mandatory_name_based_on_field_type(field) }.flatten
    end

    def mandatory_name_based_on_field_type(field)
      return [] if requester_can_not_edit(field)
      case field[:field_type]
      when 'custom_dropdown'
        names_from_section(field)
      when 'nested_field'
        names_from_dependent(field)
      else
        field[:required] ? field[:name] : []
      end
    end

    def names_from_section(field)
      mandatory_names = field[:required] ? [field[:name]] : []
      mandatory_names += Catalog::MandatorySectionFieldNames.new(params: user_passed_input, field: field).call if field[:sections]
      mandatory_names
    end

    def names_from_dependent(field)
      field[:required] ? Catalog::MandatoryDependentFieldNames.new(params: user_passed_input, field: field).call : []
    end

    def processed_user_passed_fields
      @_processed_user_passed_fields ||= begin
        user_passed_input ? user_passed_inputs_with_date_field_processed : {}
      end
    end

    def user_passed_inputs_with_date_field_processed
      user_passed_input.clone.transform_keys { |key, _value| key.delete_suffix('_date') }
    end

    def requester_can_not_edit(field)
      field[:field_options][:requester_can_edit].eql?('false')
    end

    def user_passed_input
      @_user_passed_input ||= @params[:requested_item_values]["#{@item.display_id}"][:requested_item_value_attributes]&.with_indifferent_access
    end
  end
end
