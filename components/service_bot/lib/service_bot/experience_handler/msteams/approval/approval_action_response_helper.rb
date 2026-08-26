# frozen_string_literal: true

module ServiceBot::ExperienceHandler::Msteams::Approval::ApprovalActionResponseHelper
  APPROVAL_ACTIONS = {
    FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM: {
      action: :approved,
      success_message: :approval_approve_action_success
    },
    FS_SERVICE_BOT_MSTEAMS_APPROVAL_REJECT_IN_DM: {
      action: :rejected,
      success_message: :approval_reject_action_success
    }
  }.with_indifferent_access
  AGENT_SR_APPROVAL_BUTTONS = %w(conversation_reply approval_approval_status).freeze
  REQUESTER_SR_AND_CHANGE_APPROVAL_BUTTONS = %w(approval_approval_status).freeze
  AGENT_CHANGE_APPROVAL_BUTTONS = %w(conversation_change_reply approval_approval_status).freeze


  def construct_completed_approval_response
    update_approval_details_card(metadata: completed_response_metadata)
  end

  def construct_invalid_remark_response
    ServiceBot::ExperienceHandler::Msteams::Approval::RejectForm.new(params: @params, errors: true).call
  end

  def construct_action_not_saved_response
    ServiceBot::Actions::MessagePayloadFactory.new(template_params: action_not_saved_params, template: :_error_card).task_fetch_payload
  end

  def update_approval_details_card(metadata: {})
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: dm_context,
      template: template,
      template_params: notify_params(metadata)
    ).update_card_payload
  end

  def notify_params(meta)
    {
      account_domain: account_domain,
      approval: Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail),
      meta: { buttons: buttons }.merge(meta),
      message: @message,
      view_id: view_id
    }
  end

  def dm_context
    { user_email: email_id, channel_type: @params[:channel_type].downcase }
  end

  def success_response_metadata
    {
      action_success: true,
      success_message: I18n.t("answer_bot.templates.#{APPROVAL_ACTIONS[payload[:action_id]][:success_message]}", human_display_id: approvable.human_display_id)
    }
  end

  def action_not_saved_params
    {
      message: I18n.t('answer_bot.internal_server_error')
    }
  end

  def completed_response_metadata
    {
      approval_completed: true,
      status: Itil::Approval.translate_status_by_key(approval.approval_status).downcase
    }
  end

  def approvable
    @_approvable ||= approval.approvable
  end

  def buttons
    ServiceBot::Msteams::ButtonsHelper.new(params: { approval: approval, ticket: approvable }).construct_buttons_list(buttons_list)
  end

  def template
    (Account.current.context_enhancement_in_ticket_view? && approvable.is_a?(Helpdesk::Ticket)) ? :_approval_detail_info_context_enhancement : :_approval_detail_info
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
