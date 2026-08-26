# frozen_string_literal: true

module Ticket::TicketParamsWhitelisting
  private

  def whitelist_ticket_params
     (current_user && current_user.agent?) ? true : screen_non_editable_fields
  end

  def screen_non_editable_fields
    editable_fields = fetch_editable_nested_field_names
    params.delete(:cloud_file_attachments) if !current_account.installed_apps_hash[:dropbox] && !current_account.installed_apps_hash[:box]
    params[:helpdesk_ticket]&.permit(*editable_fields)
    screen_non_editable_fields_recursively(params[:helpdesk_ticket], editable_fields)
  end

  def fetch_editable_nested_field_names
    editable_fields = []
    editable_fields.concat(fetch_editable_ticket_fields)
    editable_fields.push('name', 'attachments', 'freddy_trace_id', 'is_helpful', 'conversation_id')
    if Helpdesk::TicketField.is_attach_ci_visible?(Account.current)
      field_name = Account.current.itam_powered_from_device42? ? 'device42_cmdb_requests_attributes' : 'cmdb_requests_attributes'
      editable_fields.push(field_name.freeze)
    end
    editable_fields.push('source') if defined?(is_native_mobile?) && is_native_mobile?
    editable_fields.push('workspace_id') if Workspace.multi_workspace_mode?
    TicketConstants::ACCEPTABLE_DEFAULT_NESTED_FIELDS_ALIAS.each do |field_name_alias|
       editable_fields.push(field_name_alias[0]) if editable_fields.include? field_name_alias[1]
    end
    editable_fields
  end

  def fetch_editable_ticket_fields
    editable_ticket_fields = []
    current_portal.customer_editable_ticket_fields.includes(:nested_ticket_fields).each do |field|
      editable_ticket_fields.concat(field.nested_ticket_fields.map(&:name)) if field.like_nested_field?
      if field.field_type.eql?('custom_date'.freeze) || field.field_type.eql?('default_planned_start_date') || field.field_type.eql?('default_planned_end_date')
        editable_ticket_fields.push(field.field_name + "_date".freeze)
        editable_ticket_fields.push(field.field_name + "_time".freeze)
      else
        editable_ticket_fields.push(field.field_name)
      end
    end
    editable_ticket_fields
  end

  def screen_non_editable_fields_recursively(param_hash, editable_fields)
    return false if param_hash.nil?
    param_hash.delete_if do |key, val|
      if editable_fields.exclude? key
        if TicketConstants::ACCEPTABLE_CUSTOM_NESTED_FIELDS.include?key
          screen_non_editable_fields_recursively val, editable_fields
          false
        else
          true
        end
      end
    end
  end
end
