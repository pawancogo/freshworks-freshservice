# frozen_string_literal: true
module Offboarding
  class OffboardingData < ApplicationRecord
    include FormatDates
    include Support::EmployeeOffboardingHelper
    include LookupFields::HandlerMethods
    include SupportHelper
    include EntityAttachmentHandling
    include Support::OffboardingRequestHelper

    belongs_to_account
    self.table_name = 'offboarding_data'
    belongs_to :requestable, polymorphic: true

    validate :check_field_data

    def field_data=(field_values)
      field_json = []
      field_values&.map do |field|
        field[:options_meta]&.each { |section_field| field_checks!(section_field) }
        field_json << field_checks!(field)
      end
      write_attribute(:field_data, field_json)
      associate_attachments({asset_sw_flag: true})
    end

    def asset_data=(field_values)
      asset_json = construct_json_data(field_values)
      write_attribute(:asset_data, asset_json)
    end

    def software_data=(field_values)
      software_json = construct_json_data(field_values)
      write_attribute(:software_data, software_json)
    end

    def write_offboarding_tkt_form_field(key, field_values)
      write_attribute(key, field_values)
    end

    def field_data(options = {})
      data = read_attribute(:field_data) || {}
      transform_attachments(data, options)
      data
    end

    def asset_data(options = {})
      data = read_attribute(:asset_data) || {}
      process_2nd_stakeholder_data(data, nil, options) if options[:transform_entity_attachments]
      data
    end

    def software_data(options = {})
      data = read_attribute(:software_data) || {}
      process_2nd_stakeholder_data(data, nil, options) if options[:transform_entity_attachments]
      data
    end

    def field_info(options = {})
      fld_data = field_data(options) || []
      offboarding_field_data(fld_data, options)
    end

    def asset_field_info(options = {})
      offboarding_field_data(asset_data.dig('common_fields') || [], options)
    end

    def software_field_info(options = {})
      offboarding_field_data(software_data.dig('common_fields') || [], options)
    end

    def field_info_with_lookup_meta(lookup_meta = false)
      api_fields_with_lookup_meta(field_data, lookup_meta)
    end

    def value_by_field (field_id)
      (field_data.detect { |elem| elem['id'].eql?(field_id) } || {})['value']
    end

    private

    def construct_json_data(field_values)
      field_json = {}
      field_values&.each do |entity_id, fields|
        field_json[entity_id] = []
        fields&.each do |field|
          field.symbolize_keys!
          field_json[entity_id] << field_checks!(field)
          if field[:options] == 'dynamic' && field[:options_meta].present?
            dyn_sections = field[:options_meta]
            field_json[entity_id].last[:options_meta] = []
            dyn_sections.each  do |dyn_field|
              field_json[entity_id].last[:options_meta] << field_checks!(dyn_field)
            end
          end
        end
      end
      field_json
    end

    def field_checks!(field)
      ticket_data? ? field : format_field(field, true)
    end

    def ticket_data?
      @tkt_data ||= !requestable_type.eql?('Offboarding::OffboardingRequest')
    end

    def check_field_data
      field_data.each do |field|
        if Catalog::ItemFormField.lookup_field_check(field['type'])
          return false unless field['value'].eql?('') || validate_value(field['field_options'], false, field['value'], true)
        end
      end if field_data
      true
    end

    def bo_lookup_parent_form_module
      'employee_offboarding'
    end

    def bo_lookup_parent_form_id
      Offboarding::Constants::INITIATOR
    end

    def bo_lookup_parent_form_data
      {}
    end
  end
end
