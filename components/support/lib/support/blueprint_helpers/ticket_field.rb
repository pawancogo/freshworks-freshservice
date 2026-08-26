# frozen_string_literal: true

module Support::BlueprintHelpers::TicketField
  def choices(field, ticket = nil, current_context: Account.current, restrict_to_portal: false)
    field_type = field.field_type
    case field_type
    when "nested_field", "default_category" then
        field.translated_nested_choices
    when "default_status" then
        Helpdesk::TicketStatus.statuses_list(Account.current)
    when 'default_department'
      Itil::Department.support_choices
    when 'default_workspace' # todo: workspace logo from cache?
      workspace_options =
        if ticket.present?
          ticket.workspace
        else
          workspaces = Workspace.fetch_accessible_workspaces.reorder(:position)
          workspaces = workspaces.from_portal_workspaces if restrict_to_portal
          workspaces
        end
      WorkspaceBlueprint.render_as_hash(workspace_options, { view: :support_v2_choice })
    else
      field.translated_choices(ticket, (field_type.eql?('custom_dropdown') || field_type.eql?('custom_multi_select_dropdown')), true, workspace: current_context)
    end
  end

  def show_cc(field)
    (field.requester? && User.current && field.portal_cc_field?) && (field.all_cc_in_portal? || (User.current.departments.present? && field.company_cc_in_portal?))
  end

  def company_cc(field)
    field.requester? && User.current && field.company_cc_in_portal?
  end

  def enable_search(field)
    field.requester? && User.current && !Account.current.msp_enabled? &&
      Account.current.portal_config?(:portal_requester_search)
  end
end
