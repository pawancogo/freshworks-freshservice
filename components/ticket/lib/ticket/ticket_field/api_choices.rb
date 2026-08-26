# frozen_string_literal: true
class Ticket::TicketField::ApiChoices
  def initialize(field, apply_user_scope, options)
    @field = field
    @apply_user_scope = apply_user_scope
    @options = options
  end

  def default_priority
    TicketConstants.api_priority_list
  end

  def default_urgency
    TicketConstants.api_urgency_list
  end

  def default_impact
    TicketConstants.api_impact_list
  end

  def default_source
    Helpdesk::TicketSource.active_sources_by_id_value
  end

  def default_status
    @apply_user_scope ? Helpdesk::TicketStatus.status_names_by_id_value_with_scope : Helpdesk::TicketStatus.status_names_by_id_value
  end

  def default_ticket_type
    Workspace.ticket_types(@options[:workspace]).each_with_object([]) { |obj, arr| arr.push({id: obj.id, value: obj.value}) }
  end

  def custom_dropdown
    @field.level1_choices.each_with_object([]) do |obj, arr|
      arr.push({id: obj.id, display_id: obj.display_id,
        value: CGI.unescapeHTML(Helpdesk::HtmlSanitizer.clean(CGI.unescapeHTML(obj.value)))})
    end
  end

  def custom_multi_select_dropdown
    @field.level1_choices.each_with_object([]) do |obj, arr|
      arr.push({id: obj.display_id, value: CGI.unescapeHTML(Helpdesk::HtmlSanitizer.clean(CGI.unescapeHTML(obj.value)))})
    end
  end

  def default_department
    Account.current.departments.pluck(:id, :name).map { |id, name| { id: id, value: name } }
  end

  def default_agent
    Account.current.all_agents_from_cache.each_with_object([]) { |agent, res| res << {id: agent.user.id, value: agent.user.deactivated_name} }
  end

  def default_group
    Account.current.groups.each_with_object([]) { |obj, arr| arr << {id: obj.id, value: obj.name} }
  end

  def default_workspace
    WorkspaceBlueprint.render_as_hash(Workspace.get_workspaces([], false), view: :choices)
  end

  def method_missing(method, *args)
    []
  end
end
