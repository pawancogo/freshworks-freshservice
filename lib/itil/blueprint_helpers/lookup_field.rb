# frozen_string_literal: true
module Itil::BlueprintHelpers::LookupField
  include LookupFields::Constants
  include Itil::BusinessObject::LegoUtil

  DATA_SOURCE_CLASS_TABLE_HASH = Hash[Itil::FactoryReports::Transform::Constants::MODULE_SPECIFICS.map { |i| [i[3], i[2]] } ]
  PRIMARY_KEY_TABLE_HASH = Hash[Itil::FactoryReports::Transform::Constants::MODULE_SPECIFICS.map { |i| [i[3], i[5]] } ]

  def lookup_config(field, options)
    link = "/lookup_choices?field_name=#{field.name}&module=#{options[:module]}"
    # msp incident management handling - lookup field datasource is client specific in msp
    link = build_msp_lookup_link(field, link) if options[:module] == 'ticket' && fetch_datasources('ws_level_datasource_ids').include?(field.data_source)
    # For multi ESM mode accounts, we should filter asset lookup field based on current workspace context.
    link += "&workspace_id=#{Workspace.current.display_id}" if multi_ws_asset_lookup_field?(field.data_source)
    {
      data_source: field.data_source,
      bo_id: field.bo_id,
      condition_fields: field.lookup_condition_fields,
      link: link
    }
  end

  def multi_ws_asset_lookup_field?(data_source)
    LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:assets] == data_source && Workspace.multi_workspace_mode? && Workspace.current
  end

  def field_type(field)
    if field.all_lookup_location_field?
      field.custom_lookup_field? ? (fetch_datasources('location_field_type') || 'custom_dropdown').freeze : 'custom_multi_select_dropdown'.freeze
    else
      field.field_type
    end
  end

  def association_hash(field, base_resource)
    if field.bo_lookup?
      business_object = Account.current.business_objects.find_by(id: field.bo_id)
      return {} if business_object.nil?
      referred_resource = get_bo_analytics_module_name(business_object.lego_entity_id)
      referred_attribute = 'bo_display_id'
      referred_resource_module_id = business_object.lego_entity_id
    else
      data_source_class = DATA_SOURCE_CLASSES[field.data_source] || LookupFields::Constants::ITAM_DATA_SOURCE_CLASSES_ANALYTICS[field.data_source]
      referred_resource = DATA_SOURCE_CLASS_TABLE_HASH[data_source_class].to_s
      referred_attribute = PRIMARY_KEY_TABLE_HASH[data_source_class].to_s
      referred_resource_module_id = nil
    end
    Rails.logger.info "Reffered resource is nil for field: #{field.label}  with datasource: #{field.data_source}" if referred_resource.blank?
    return {} if referred_resource.blank?
    column = field.column_name || field.prefered_ff_col
    associations_hash = {
      "baseResource": base_resource.eql?('catalog_requested_item') ? 'helpdesk_ticket' : base_resource,
      "baseResourceModuleId": nil,
      "referredResource": referred_resource,
      "referredResourceModuleId": referred_resource_module_id,
      "associationType": "ONE_TO_MANY"
    }
    if field.multi_lookup_field?
      multiselect_join_column = multiselect_value_module(field)[0]
      multiselect_module_name = multiselect_value_module(field)[1]
      multiselect_value_column = base_resource.eql?('catalog_requested_item') ? 'lookup_value_id' : 'value_id'
      associations_hash[:joinConditions] = [
        {
          "referredResource": multiselect_module_name,
          "baseResource": base_resource,
          "baseResourceModuleId": nil,
          "baseAttribute": multiselect_join_column,
          "referredAttribute": multiselect_join_column,
          "sortIndex": base_resource.eql?('catalog_requested_item') ? 1 : 0
        },
        {
          "referredResource": multiselect_module_name,
          "baseResource": base_resource,
          "baseAttribute": "account_id",
          "baseResourceModuleId": nil,
          "referredAttribute": "account_id",
          "sortIndex": base_resource.eql?('catalog_requested_item') ? 1 : 0
        },
        {
          "baseAttribute": multiselect_value_column,
          "baseResource": multiselect_module_name,
          "baseResourceModuleId": nil,
          "referredAttribute": referred_attribute,
          "referredResource": referred_resource,
          "referredResourceModuleId": referred_resource_module_id,
          "sortIndex": base_resource.eql?('catalog_requested_item') ? 2 : 1
        },
        {
          "baseAttribute": "account_id",
          "baseResource": multiselect_module_name,
          "baseResourceModuleId": nil,
          "referredAttribute": "account_id",
          "referredResource": referred_resource,
          "referredResourceModuleId": referred_resource_module_id,
          "sortIndex": base_resource.eql?('catalog_requested_item') ? 2 : 1
        }
      ]
      associations_hash["mapping_table"] = multiselect_module_name
      associations_hash["associationFilter"] = [{
          "baseResource": base_resource,
          "referredResource": multiselect_module_name,
          "conditions": [{
            "attribute": "column_name",
            "value": column
          }]
      }]
    else
      associations_hash[:joinConditions] = [
        {
          "referredResource": referred_resource,
          "referredResourceModuleId": referred_resource_module_id,
          "baseResource": base_resource,
          "baseResourceModuleId": nil,
          "baseAttribute": column,
          "referredAttribute": referred_attribute
        },
        {
          "referredResource": referred_resource,
          "referredResourceModuleId": referred_resource_module_id,
          "baseResource": base_resource,
          "baseAttribute": "account_id",
          "baseResourceModuleId": nil,
          "referredAttribute": "account_id"
        }
      ]
      associations_hash[:joinConditions].each { |hsh| hsh["sortIndex"] = 1 } if base_resource.eql?('catalog_requested_item')
    end
    base_resource.eql?('catalog_requested_item') ? additional_associations_hash(associations_hash, referred_resource_module_id) : associations_hash
  end

  def additional_associations_hash(associations_hash, referred_resource_module_id)
    additional_associations_hash_cond = [
      {
        "referredResource": "catalog_requested_item",
        "referredResourceModuleId": referred_resource_module_id,
        "baseResource": "helpdesk_ticket",
        "baseResourceModuleId": nil,
        "baseAttribute": "ticket_id",
        "referredAttribute": "ticket_id",
        "sortIndex": 0
      },
      {
        "referredResource": "catalog_requested_item",
        "referredResourceModuleId": referred_resource_module_id,
        "baseResource": "helpdesk_ticket",
        "baseAttribute": "account_id",
        "baseResourceModuleId": nil,
        "referredAttribute": "account_id",
          "sortIndex": 0
      }
    ]
    associations_hash[:joinConditions].insert(0, *additional_associations_hash_cond)
    associations_hash
  end

  def multiselect_value_module(field)
    if field.is_a?(Helpdesk::TicketField)
      %w(ticket_id ticket_multiselect_values)
    elsif field.is_a?(Itil::CustomFormField)
      %w(change_id itil_change_multiselect_values)
    elsif field.is_a?(EmployeeOnboardingFormField)
      %w(onboarding_request_id onboarding_requests_multiselect_values)
    elsif field.is_a?(Offboarding::InitiatorFormField)
      %w(offboarding_request_id offboarding_requests_multiselect_values)
    else
      %w(requested_item_id catalog_requested_item_multiselect_values)
    end
  end

  private

  def build_msp_lookup_link(field, link)
    is_location_field = field.data_source.eql?(1)
    link = "/api/_/search/autocomplete/locations" if is_location_field
    query_params = ["include_workspace=true"]
    unless Workspace.current.global?
      if fetch_datasources('user_model_datasource_ids').include?(field.data_source)
        param_key = "belongs_to_workspace_id"
      elsif fetch_datasources('dept_loc_datasource_id').include?(field.data_source)
        param_key = "workspace_id"
      end
      query_params << "#{param_key}=#{Workspace.current.display_id}" if param_key
    end
    "#{link}#{is_location_field ? "?" : "&"}#{query_params.join('&')}"
  end
end
