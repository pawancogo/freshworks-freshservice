#frozen_string_literal: true
class OnboardingData < ApplicationRecord

  include FormatDates 
  include EmpOnboardingCatalogItemMethods
  include Support::EmployeeOnboardingHelper
  include SupportHelper # TODO - Priya - we need only formatted_date. Should we include entire module
  include EntityAttachmentHandling

  belongs_to_account
  self.table_name = "onboarding_data"
  belongs_to :requestable, polymorphic: true

  def field_data=(field_values)
    field_json = []
    field_values.map do |field|
      field[:options_meta]&.each { |section_field| field_checks!(section_field) }
      field_json << field_checks!(field)
    end
    write_attribute(:field_data, field_json)
    associate_attachments
  end

  def item_data=(item_values)
    item_json = {}
    item_values.each do |item_id, item_fields|
      item_json[item_id] = item_id.eql?(:additional_data) ? item_fields : []
      if item_fields.present? && item_json[item_id].blank?
        item_fields.each do |field|
          field.symbolize_keys!
          item_json[item_id] << field_checks!(field)
          if field[:options] == "dynamic" && field[:options_meta].present?
            dyn_sections = field[:options_meta]
            item_json[item_id].last[:options_meta] = []
            dyn_sections.each{|dyn_field|
               item_json[item_id].last[:options_meta] << field_checks!(dyn_field)
            }
          end
        end
      end
    end
    write_attribute(:item_data, item_json)
  end

  def field_data(options = {})
    data = read_attribute(:field_data) || {}
    transform_attachments(data, options)
    data
  end

  def item_data
    read_attribute(:item_data) || {}
  end

  # retrieve field info - label vs value
  def field_info(options = {})
    onboarding_field_data(field_data(options), options)
  end

  def field_info_with_lookup_meta(lookup_meta = false)
    api_fields_with_lookup_meta(field_data, lookup_meta)
  end
  # retrieve the item info from catalog items
  def items
    return [] if item_data.blank?
    item_data_fields = {}
    item_additional_data = {}
    item_data.select { |key, value| key.eql?("additional_data") ? item_additional_data[key] = value : item_data_fields[key] = value }
    items = items_list(catalog_item_scoper.where(id: item_data_fields.keys).includes(:icon), 0, nil, item_additional_data)
    items
  end

  def value_by_field (field_id)
    (field_data.detect { |elem| elem['id'].eql?(field_id) } || {})['value']
  end

  # Avoiding actual retrieval of field from Formserv and reusing the type stored in OnboardingData
  def lookup_field? (field_id)
    field_type(field_id) == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint]
  end

  private

  def field_type (field_id)
    (field_data.detect { |elem| elem['id'].eql?(field_id) } || {})['type']
  end
  
  def field_checks!(field)
    ticket_data? ? field : format_field(field,true)
  end
  
  def ticket_data?
    @tkt_data ||= !self.requestable_type.eql?('OnboardingRequest')
  end

end
