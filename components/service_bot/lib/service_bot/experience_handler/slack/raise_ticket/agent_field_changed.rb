# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::RaiseTicket::AgentFieldChanged
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::WorkspaceHelper
  def initialize(params:)
    @params = params
    @account = Account.current
    set_current_workspace
  end

  def call
    return {} unless group_field_required?
    view
  end

  private

  def group_field_required?
    @account.ticket_fields.where(required_scope).exists?(name: 'group')
  end

  def required_scope
    User.current.helpdesk_agent? ? { required: true } : { required_in_portal: true }
  end

  def view
    {
      "type": 'VIEW_UPDATE',
      "view": simple_view
    }
  end

  def simple_view
    ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView.new(
      params: @params,
      external_template_params: {
        groups_for_selected_agent: groups_for_selected_agent,
        clear_value: {
          group: !agent_belongs_to_selected_group?
        }
      }
    ).call
  end

  def groups_for_selected_agent
    @_groups_for_selected_agent ||= @account.users.where(helpdesk_agent: true).find(selected_agent_id).groups
  end

  def selected_agent_id
    @_selected_agent_id ||= selected_option('agent')
  end

  def agent_belongs_to_selected_group?
    selected_group_id && groups_for_selected_agent.exists?(id: selected_group_id)
  end

  def selected_group_id
    @_selected_group_id ||= selected_option('group')
  end
end
