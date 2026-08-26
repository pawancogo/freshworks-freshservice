# frozen_string_literal: true
module Support::Tickets::NewMethods
  private

  def customer_editable_fields(view:)
    context = Account.current.multiple_portals_itsm_enabled? ? current_context_for_portal : current_context
    customer_editable_fields = current_portal.optimised_ticket_fields_scoper(workspace: context).customer_editable
    bound_context = context.try(:global_workspace?) ? Account.current : context
    ::Ticket::TicketFieldBlueprint.render_as_json(customer_editable_fields, view: view, current_context: bound_context)
  end

  def ticket_json(view: :support_new)
    if Account.current.multiple_portals_itsm_enabled? && !::Portal.current_or_main.atleast_one_accessible_ws_mapped?
      return {
        no_portal_workspaces_mapped: true,
        no_portal_workspaces_mapped_message: I18n.t('support_portal.empty_states.tickets')
      }
    end

    ticket_json = { ticket_fields: customer_editable_fields(view: view), sections: sections_json,
      ci_fields: ci_fields_json, current_user: current_user }
    fetch_view(view)
    ticket_json[:workspace_field] = workspace_field if ws_editable_in_portal?
    ticket_json
  end

  def sections_json
    sections = current_account.ticket_sections.includes(:section_fields, :section_picklist_mappings)
    Support::Utils::TicketFields.section_data_hash(sections, current_account)
  end

  def ci_fields_json
    return unless current_user && current_account.features_included?(:cmdb) && Helpdesk::TicketField.is_attach_ci_visible?(current_account)
    current_user.config_items.active.as_blueprint(view: :support)
  end

  def current_context
    @current_context ||= begin
      if Workspace.multi_workspace_mode?
        Account.current.workspaces_from_cache_by_display_ids.fetch(ticket_workspace_id, Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
      elsif Workspace.single_workspace_mode
        Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]
      else
        Account.current
      end
    end
  end

  def current_context_for_portal
    @_current_context_for_portal ||= begin
      if ::Portal.current_or_main.only_one_ws_mapped?
        Account.current.workspaces_from_cache_by_display_ids[::Portal.current_or_main.first_mapped_ws_id]
      else
        Account.current.workspaces_from_cache_by_display_ids.fetch(ticket_workspace_id, Account.current.workspaces_from_cache_by_display_ids[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
      end
    end
  end

  def workspace_field
    @workspace_field ||= ::Ticket::TicketFieldBlueprint.render_as_json(Account.current.ticket_fields.find_by(field_type: 'default_workspace'), {view: fetch_view})
  end

  def ws_editable_in_portal?
    Workspace.multi_workspace_mode? && workspace_field.dig('editable_in_portal') && (Workspace.multiple_accessible_workspaces?)
  end

  def workspace_id_from_params
    workspace_id = params.dig(:helpdesk_ticket, :workspace_id) || params[:workspace_id]
    workspace_id ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if action.eql?(:new) && ws_editable_in_portal?
    workspace_id.to_i
  end

  def fetch_view(view = :support_new)
    @view ||= view
  end

  def ticket_workspace_id
    WorkspaceStrategies::Helpers::Ticket.fetch('ticket_workspace_id', workspace_id_from_params, ws_editable_in_portal?)
  end
end
