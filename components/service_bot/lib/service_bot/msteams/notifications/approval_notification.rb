# frozen_string_literal: true
class ServiceBot::Msteams::Notifications::ApprovalNotification
  AGENT_SR_APPROVAL_BUTTONS = %w(approve reject conversation_reply approval_approval_status).freeze
  REQUESTER_SR_AND_CHANGE_APPROVAL_BUTTONS = %w(approve reject approval_approval_status).freeze
  AGENT_CHANGE_APPROVAL_BUTTONS = %w(approve reject conversation_change_reply approval_approval_status).freeze

  include ServiceBot::Helpers::AccountDomainHelper

  def initialize(params:)
    @params = params
  end

  def call
    send_notification
  end

  private

  def send_notification
    ServiceBot::Actions::PostMessage.new(payload: payload).call
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: dm_context,
      template: template,
      template_params: notify_params
    ).teams_dm_payload
  end

  def notify_params
    {
      account_domain: account_domain,
      approval: Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail),
      meta: { buttons: buttons },
      hide_title: @params[:hide_title]
    }
  end

  def approval
    @_approval ||= @params[:approval]
  end

  def dm_context
    { user_email: @params[:user_email] || @params[:approver].email, channel_type: 'ms_teams', channel_unique_id: @params[:workspace_id] }
  end

  def approvable
    @_approvable ||= approval.approvable
  end

  def buttons
    ServiceBot::Msteams::ButtonsHelper.new(params: { approval: approval, ticket: approvable }).construct_buttons_list(buttons_list)
  end

  def template
    (Account.current.context_enhancement_in_ticket_view? && approvable.is_a?(Helpdesk::Ticket)) ? :approval_detail_context_enhancement : :approval_detail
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
