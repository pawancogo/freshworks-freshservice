class Itil::TicketTemplatesController < Itil::FormTemplatesController
  def mod_name
    :ticket
  end

  protected

  def scoper
    WorkspaceStrategies::Scoper::Base.new(mod: :ticket_templates, workspace: Workspace.current, include_global: false).call
  end

  def default_date_fields
  	Account.current.workload_management_enabled? ? %w(planned_start_date planned_end_date) : []
  end

  def fetch_plan_attachments
  end

end