# frozen_string_literal: true
module Ticket::TicketFilterConstants
  extend self

  # query hash contains an array of hashes containing the below keys -
  # query_hash: [:condition, :operator, :type, :value, :datasource]
  # value can be of type String|Boolean|Hash
  # rails 5 allows only one of scalar/hash/array formats for parameter keys
  # removing the nested keys temporarily, until datetime is moved from hash to scalar type.
  def permitted_fields
    [:name, :order_by, :order_type, :per_page, :visibility, :group_id, :query_hash, :advanced_query_hash, advanced_query_hash: {}].freeze
  end

  def all_operators
    @all_operators ||= %w(is is_not is_in is_not_in is_greater_than is_greater_than_or_equal is_less_than_or_equal due_by_op contains in_the_last in_the_next is_in_the_range on is_provided is_not_provided).freeze
  end

  def array_valued_operators
    @array_valued_operators ||= %w(is_in is_not_in due_by_op).freeze
  end

  def query_type_options
    @query_type_options ||= %w(default custom_field).freeze
  end

  def excluded_conditions
    @excluded_conditions ||= %w(spam deleted).freeze
  end

  def evaluate_on_options
    @evaluate_on_options ||= %w(requester associated_assets impacted_services service_item workspace)
  end

  def evaluate_on_options_with_itam_fields
    @evaluate_on_options_with_itam_fields ||= %w(requester associated_inventory impacted_itam_services service_item workspace )
  end

  def autocomplete_fields
    %W(requester_id created_by helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.created_by} requester_requester_group_ids associated_assets impacted_services catalog_item_ids).tap do |arr|
      # because rename_conditions_mapping
      if Account.current.department_search_enabled?
        arr.push('department_id')
        arr.push('department_id_value')
        arr.push('requester_department_ids')
      end
      arr.concat(ItamAdvancedFilterConstants::ASSOCIATED_ITAM_AUTOCOMPLETE_FIELDS) if Account.current.itam_powered_from_device42?
      arr.push('requester_location_id') if WorkspaceStrategies::Helpers::Ticket.fetch(:requester_location_autocomplete?)
      arr.push('workspace_id') if Account.current.msp_ws_multi_select?
    end
  end

  def itam_fields_to_ignore # values for these fields will be set in frontend
    @itam_fields_to_ignore ||= %w(associated_itam_devices associated_itam_device_physicalsubtypes associated_itam_assets associated_itam_asset_types associated_itam_resources impacted_itam_business_services impacted_itam_business_services_types)
  end

  # { 'custom field col ^(starts with)' => 'table name' }
  def custom_fields_tables_scope_map
    {
      'lf_bigint' => 'helpdesk_ticket_additional_data.',
      'ff' => 'flexifields.',
      'gf' => 'helpdesk_ticket_additional_data.',
      'mstf' => 'helpdesk_ticket_ms_values.'
    }
  end

  def default_conditional_fields
    @default_conditional_fields ||= %w(status priority urgency impact ticket_type source due_by fr_due_by requester_id created_by responder_id group_id department_id category sub_category item_category created_at tags watcher_ids ml_predicted planned_start_date planned_end_date asset_id agent_groups.user_id share_type status_page_incident_id post_incident_report xla_score_level).freeze
  end

  def adv_default_conditional_fields
    @common_field ||= %w(association_type requester_vip requester_location_id requester_department_ids requester_requester_group_ids catalog_item_ids catalog_category_ids closed_date resolved_date updated_at due_by_date fr_due_by_date workspace_state xla_score)
    default_conditional_fields | @common_field | adv_default_conditional_itam_fields
  end

  def adv_default_conditional_itam_fields
    if Account.current.itam_powered_from_device42?
      %w(associated_itam_ci_managed_by_groups associated_itam_ci_managed_bys associated_itam_category associated_itam_asset_types associated_itam_device_types associated_itam_device_physicalsubtypes associated_itam_device_virtualsubtypes associated_itam_resource_types associated_itam_assets associated_itam_devices associated_itam_resources impacted_itam_services_managed_by_groups impacted_itam_services_managed_bys impacted_itam_business_services_types impacted_itam_business_services).freeze
    else
      %w(associated_assets associated_asset_types associated_asset_managed_bys associated_asset_managed_by_groups impacted_services impacted_services_types impacted_services_managed_bys impacted_services_managed_by_groups).freeze
    end
  end

  def custom_conditional_field_types
    @custom_conditional_field_types ||= %w(custom_dropdown nested_field nested_child custom_lookup custom_checkbox custom_date).freeze
  end

  def adv_custom_conditional_field_types
    @adv_custom_conditional_field_types ||= %w(custom_dropdown nested_field nested_child custom_lookup custom_checkbox custom_date custom_number custom_decimal custom_multi_select_dropdown custom_multi_lookup)
  end

  def rename_conditions_mapping
    @rename_conditions_mapping ||= {
      'fr_due_by' => 'frDueBy',
      'department_id' => 'department_id_value',
      'tags' => "#{Helpdesk::Tag.table_name}.name",
      'watcher_ids' => "#{Helpdesk::Subscription.table_name}.user_id",
      'ml_predicted' => "#{Helpdesk::SchemaLessTicket.table_name}.#{Helpdesk::SchemaLessTicket.ml_tfs_attributes}",
      'asset_id' => "#{Cmdb::Request.table_name}.item_id",
      'share_type' => "#{Helpdesk::Subscription.table_name}.share_type",
      'created_by' => "#{Helpdesk::SchemaLessTicket.table_name}.#{Helpdesk::SchemaLessTicket.created_by}",
      'status_page_incident_id' => "#{Helpdesk::SchemaLessTicket.table_name}.#{Helpdesk::SchemaLessTicket.status_page_ref_id}",
      'post_incident_report' => "#{Helpdesk::PostIncidentReport.table_name}.ticket_id"
     }.freeze
  end
end
