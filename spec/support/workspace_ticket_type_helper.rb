# frozen_string_literal: true

module WorkspaceTicketTypeHelper
  def setup_ticket_form_fields_for_workspace(options = {})
    create_ticket_workspace_default_field unless @account.ticket_fields.detect { |field| field.field_type.eql?('default_workspace') }
    migrate_existing_ticket_fields_to_global_workspace
    ticket_form_field_mapping(workspace_display_id: options[:workspace_display_id] || primary_workspace.display_id)
  end

  def create_ticket_workspace_default_field
    @account.ticket_fields.create(ticket_workspace_default_field_params)
  end

  def ticket_workspace_default_field_params
    params = {
      name: 'workspace_id',
      label: 'Workspace',
      label_in_portal: 'Issue related to',
      description: 'Default Workspace',
      field_type: 'default_workspace',
      choices: [],
      position: 0,
      required: 1,
      visible_in_portal: 1,
      required_for_closure: 1
    }
    params
  end

  def migrate_existing_ticket_fields_to_global_workspace
    @account.ticket_fields.each do |field|
      next if field.name.eql?('workspace_id') || field.name == "major_incident_type_#{Account.current.id}"
      field.update(workspace_id: global_workspace.display_id)
    end
  end

  def ticket_form_field_mapping(options = {})
    Helpdesk::TicketFieldWsMapping.where(workspace_id: options[:workspace_display_id]).delete_all
    @account.ticket_fields.where(workspace_id:[global_workspace.display_id, options[:workspace_display_id]]).order(:position).each do |field|
      mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: options[:workspace_display_id])
      Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: options[:workspace_display_id]) unless mapping
    end
  end

  def seed_ticket_type_data(workspace, template_type, new_types = true)
    Helpdesk::FieldChoiceWsMapping.where(workspace_id: workspace.display_id).delete_all
    populate_new_types if new_types
    send("seed_#{template_type}_workspace_data", workspace)
  end

  def populate_new_types
    type_field = @account.ticket_fields.find_by(name: 'ticket_type')
    type_field.picklist_values.create({ value: 'Case', position: 3})
    type_field.picklist_values.create({ value: 'Query', position: 4})
    type_field.picklist_values.create({ value: 'Issue', position: 5})
    type_field.picklist_values.create({ value: 'Request', position: 6})
  end

  def global_ws_tkt_fields
    tkt_type_field = @account.ticket_fields.find_by(name: 'ticket_type')
    { tkt_type_picklist_values: tkt_type_field.picklist_values, tkt_type_field_id: tkt_type_field.id }
  end

  def seed_it_workspace_data(workspace)
    enabled_choices = []
    tkt_type_picklist_values = global_ws_tkt_fields
    tkt_type_picklist_values[:tkt_type_picklist_values].each do |picklist_value|
      enabled_choices << picklist_value.display_id if ['Incident', 'Service Request'].include?(picklist_value.value)
    end
    Helpdesk::FieldChoiceWsMapping.create(account_id: @account.id, field_id: tkt_type_picklist_values[:tkt_type_field_id], workspace_id: workspace.display_id, choice_options: "{\"enabled_choices\":#{enabled_choices}}")
  end

  def seed_hr_workspace_data(workspace)
    enabled_choices = []
    tkt_type_picklist_values = global_ws_tkt_fields
    tkt_type_picklist_values[:tkt_type_picklist_values].each do |picklist_value|
      if picklist_value.value.eql?('Case')
        enabled_choices << picklist_value.display_id
        break
      end
    end
    Helpdesk::FieldChoiceWsMapping.create(account_id: @account.id, field_id: tkt_type_picklist_values[:tkt_type_field_id], workspace_id: workspace.display_id, choice_options: "{\"enabled_choices\":#{enabled_choices}}")
  end

  def seed_facilities_workspace_data(workspace)
    enabled_choices = []
    tkt_type_picklist_values = global_ws_tkt_fields
    tkt_type_picklist_values[:tkt_type_picklist_values].each do |picklist_value|
      enabled_choices << picklist_value.display_id if picklist_value.value.eql?('Case')
    end
    Helpdesk::FieldChoiceWsMapping.create(account_id: @account.id, field_id: tkt_type_picklist_values[:tkt_type_field_id], workspace_id: workspace.display_id, choice_options: "{\"enabled_choices\":#{enabled_choices}}")
  end

  def seed_legal_workspace_data(workspace)
    enabled_choices = []
    tkt_type_picklist_values = global_ws_tkt_fields
    tkt_type_picklist_values[:tkt_type_picklist_values].each do |picklist_value|
      enabled_choices << picklist_value.display_id if picklist_value.value.eql?('Request')
    end
    Helpdesk::FieldChoiceWsMapping.create(account_id: @account.id, field_id: tkt_type_picklist_values[:tkt_type_field_id], workspace_id: workspace.display_id, choice_options: "{\"enabled_choices\":#{enabled_choices}}")
  end

  def seed_finance_workspace_data(workspace)
    seed_legal_workspace_data(workspace)
  end

  def seed_all_purpose_workspace_data(workspace)
    seed_legal_workspace_data(workspace)
  end

  def seed_blank_template_workspace_data(workspace)
    seed_legal_workspace_data(workspace)
  end
end
