# frozen_string_literal: true
module Itil
  module ItTasksServiceItemsHelper
    include LookupFields::BoLookupHelper

    def build_custom_fields_data(fields, field_key, values, response_view, idx)
      custom_fields_hash = additional_data['service_items'][field_key][idx]['custom_fields']

      case response_view
      when :expanded
        get_expanded_view(fields, field_key, values, idx)
      when :ui
        fields.each do |field|
          value = values[field.name]
          enrich_value = field.lookup_field? || field.multi_lookup_field? || field.attachment_field?
          custom_fields_hash[field.name] = extract_field_value(field, value, enrich_value)
        end
      end
    end

    def get_expanded_view(fields, field_key, values, idx)
      response = fields.map do |field|
        value = values[field.name]
        {
          name: field.name,
          label: field.label,
          value: extract_field_value(field, value, true),
          type: field.field_type.to_s.sub('custom_', '')
        }
      end
      additional_data['service_items'][field_key][idx]['custom_fields'] = response
    end

    def extract_field_value(field, value, enrich_value)
      return nil if value.blank?

      return value unless enrich_value

      case
      when field.dropdown?
        extract_dropdown_value(field, value)
      when field.multi_select_dropdown?
        extract_multi_select_value(field, value)
      when field.lookup_field?
        extract_lookup_value(field, value)
      when field.multi_lookup_field?
        extract_multi_lookup_values(field, value)
      when field.attachment_field?
        extract_attachment_value(value)
      else
        value
      end
    end

    def extract_attachment_value(value)
      attachment_ids = value.map(&:to_i)
      return [] if attachment_ids.blank?

      attachments = Account.current.attachments.where(id: attachment_ids)
      Helpdesk::AttachmentBlueprint.render_as_hash(attachments, view: :private_api)
    end

    def extract_dropdown_value(field, value)
      choice = field.choices.find { |c| c.value == value }
      choice ? { id: choice.id, value: choice.value } : value
    end

    def extract_multi_select_value(field, values)
      return [] unless values.is_a?(Array)

      field.choices.filter_map do |choice|
        { id: choice.id, value: choice.value } if values.include?(choice.id)
      end
    end

    def extract_lookup_value(field, value)
      label = field.bo_lookup? ? bo_source_values(field.bo_id, value) : LookupFields::ViewHandler.get_datasource_value(field.data_source, value)
      { id: value, name: label }
    end

    def extract_multi_lookup_values(field, values)
      return [] unless values.is_a?(Array)

      values.map do |val|
        label = field.bo_lookup? ? bo_source_values(field.bo_id, val) : LookupFields::ViewHandler.get_datasource_value(field.data_source, val)
        { id: val, name: label }
      end
    end
  end
end
