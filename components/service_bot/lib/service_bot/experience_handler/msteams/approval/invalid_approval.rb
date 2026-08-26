# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Msteams::Approval::InvalidApproval
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  include ServiceBot::Helpers::AccountDomainHelper
  include ServiceBot::ExperienceHandler::Msteams::ApprovalFinder
  AGENT_SR_APPROVAL_BUTTONS = %w(conversation_reply approval_approval_status).freeze
  REQUESTER_SR_AND_CHANGE_APPROVAL_BUTTONS = %w(approval_approval_status).freeze
  AGENT_CHANGE_APPROVAL_BUTTONS = %w(conversation_change_reply approval_approval_status).freeze


  def initialize(params:, approval_status:)
    @params = params
    @approval_status = approval_status
  end

  def call
    handle_invalid_approval
  end

  private

  def handle_invalid_approval
    update_approval_details_card
    open_approval_form_response
  end

  def update_approval_details_card
    ServiceBot::Actions::TeamsHooks.new(payload: update_card_payload).call
  end

  def update_card_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: dm_context,
      template: template,
      template_params: notify_params
    ).teams_dm_payload.merge(view_id: view_id)
  end

  def notify_params
    {
      account_domain: account_domain,
      approval: Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail),
      meta: { approval_completed: true, status: approval_status, buttons: buttons },
      message: I18n.t('answer_bot.templates.approval_completed', human_display_id: approvable.human_display_id, status: approval_status),
      hide_button: true
    }
  end

  def open_approval_form_response
    ServiceBot::Actions::MessagePayloadFactory.new(template_params: template_values, template: :approval_completed).task_fetch_payload
  end

  def template_values
    {
      approval_type: I18n.t("answer_bot.templates.#{payload[:approval_action]}"),
      human_display_id: approvable.human_display_id,
      approval_status: approval_status,
      width: 'small'
    }
  end

  def approval_status
    Itil::Approval.translate_status_by_key(@approval_status).downcase
  end

  def dm_context
    { user_email: email_id, channel_type: @params[:channel_type].downcase }
  end

  def template
    case
    when approval_status.eql?('cancelled')
      :error_card
    when approvable.is_a?(Helpdesk::Ticket) && Account.current.context_enhancement_in_ticket_view?
      :approval_detail_context_enhancement
    else
      :approval_detail
    end
  end

  def approvable
    @_approvable ||= approval.approvable
  end

  def buttons
    ServiceBot::Msteams::ButtonsHelper.new(params: { approval: approval, ticket: approvable }).construct_buttons_list(buttons_list)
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
