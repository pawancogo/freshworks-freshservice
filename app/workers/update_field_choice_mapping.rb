# frozen_string_literal: true
class UpdateFieldChoiceMapping < BaseWorker
  sidekiq_options queue: :itil_field_update

  def perform(args)
    account = Account.current
    module_type = args[:mod_type].gsub('_field', '')
    enabled_choices = args[:enabled_choices]
    custom_field = account.safe_send("#{module_type}_fields").find_by(id: args[:field_id])
    return if custom_field.blank?
    picklist_ids = args[:picklist_ids]
    # Creating mapping with ticket category field for all category fields
    custom_field = account.ticket_fields.category_field if custom_field.category_field? && module_type != 'ticket_field'
    mapping_data_for_workspaces(custom_field, enabled_choices, picklist_ids) if enabled_choices.present?
  end

  private

  def create_mapping_data_for_field(choice_ids, workspace, custom_field)
    mapping_data = custom_field.choice_mapping_for_ws(workspace)
    mapping_data.update({enabled_choices: choice_ids}) && return if mapping_data.present?
    mapping_data = custom_field.field_choice_ws_mappings.build({enabled_choices: choice_ids, workspace_id: workspace.display_id})
    mapping_data.save
  end

  def mapping_data_for_workspaces(custom_field, enabled_choices, picklist_ids)
    Account.current.workspaces.visible.each do |workspace|
      choice_list = enabled_choices
      ws_mapping = custom_field.choice_mapping_for_ws(workspace)
      enabled_ids = []
      # remove deleted choices from list 1,3,4 - (1,3,4 - 1,4,5) = 1,4 (assuming 3 is deleted)
      enabled_ids = ws_mapping.enabled_choices - (ws_mapping.enabled_choices - picklist_ids) if ws_mapping.present?
      choice_list = choice_list | enabled_ids
      create_mapping_data_for_field(choice_list, workspace, custom_field)
    end
  end
end
