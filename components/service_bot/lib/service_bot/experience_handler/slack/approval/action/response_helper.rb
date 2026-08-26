# frozen_string_literal: true

module ServiceBot::ExperienceHandler::Slack::Approval::Action::ResponseHelper
  APPROVAL_ACTIONS = {
    FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM: {
      action: :approved,
      success_message: :approval_approve_action_success,
      title: 'approval_approve'
    },
    FS_SERVICE_BOT_SLACK_APPROVAL_REJECT_IN_DM: {
      action: :rejected,
      success_message: :approval_reject_action_success,
      title: 'approval_reject'
    }
  }.with_indifferent_access

  AGENT_SR_APPROVAL_BUTTONS = %w(conversation_reply approval_approval_status).freeze
  REQUESTER_SR_AND_CHANGE_APPROVAL_BUTTONS = %w(approval_approval_status).freeze
  AGENT_CHANGE_APPROVAL_BUTTONS = %w(conversation_change_reply approval_approval_status).freeze


  def buttons
    ServiceBot::Actions::ButtonsHelper.new(params: { approval: approval, ticket: approvable }).construct_buttons_list(buttons_list)
  end

  def human_display_id
    @_human_display_id ||= approvable.human_display_id
  end

  def current_approval_status
    Itil::Approval.translate_status_by_key(approval.approval_status).downcase
  end

  def approvable
    @_approvable ||= approval.approvable
  end

  def buttons_list
    case
    when approvable.is_a?(Helpdesk::Ticket) && User.current.agent?
      AGENT_SR_APPROVAL_BUTTONS
    when approvable.is_a?(Itil::Change) && User.current.agent?
      AGENT_CHANGE_APPROVAL_BUTTONS
    else
      REQUESTER_SR_AND_CHANGE_APPROVAL_BUTTONS
    end
  end
end
