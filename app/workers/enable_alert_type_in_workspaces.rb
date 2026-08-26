# frozen_string_literal: true
class EnableAlertTypeInWorkspaces < BaseWorker
  sidekiq_options queue: :itil_field_update

  def perform(_args)
    account = Account.current
    type_field = account.ticket_fields.find_by(field_type: 'default_ticket_type')
    alert_type = type_field.picklist_values.find_by(value: TicketConstants::ALERT)

    account.workspaces.where.not(template_type: Workspace::TEMPLATE_TYPE[:global]).each do |workspace|
      next if !workspace.incident_enabled?
      mapping = type_field.choice_mapping_for_ws(workspace)
      next if mapping.enabled_choices.include?(alert_type.display_id)
      mapping.update(enabled_choices: workspace.ticket_types_from_cache.map(&:display_id).push(alert_type.display_id))
    end
  end
end
