# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::RaiseTicket::GroupFieldChanged
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::WorkspaceHelper

  def initialize(params:)
    @params = params
    @account = Account.current
    set_current_workspace
  end

  def call
    return {} unless agent_field_required?
    view
  end

  private

  def agent_field_required?
    @account.ticket_fields.where(required_scope).exists?(name: 'agent')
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
        agents_in_the_selected_group: agents_in_the_selected_group,
        clear_value: {
          agent: !selected_agent_belongs_to_group?
        }
      }
    ).call
  end

  def agents_in_the_selected_group
    @_agents_in_the_selected_group ||= @account.groups.find(selected_group_id).agents
  end

  def selected_group_id
    @_selected_group_id ||= selected_option('group')
  end

  def selected_agent_belongs_to_group?
    selected_agent_id && agents_in_the_selected_group.exists?(id: selected_agent_id)
  end

  def selected_agent_id
    @_selected_agent_id ||= selected_option('agent')
  end
end
