# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Approval::InvalidApproval
  include ServiceBot::Helpers::ApprovalHelper
  include ServiceBot::Helpers::AccountDomainHelper
  include ServiceBot::ExperienceHandler::Slack::ApprovalFinder
  include ServiceBot::Slack::Notifications::Dm::ApprovalNotificationResponseHelper
  include ServiceBot::ExperienceHandler::Slack::HomeTabMetadata
  APPROVAL_TYPE = {
    FS_SERVICE_BOT_SLACK_OPEN_APPROVE_MODAL_IN_DM: 'approval_approve',
    FS_SERVICE_BOT_SLACK_OPEN_REJECT_MODAL_IN_DM: 'approval_reject'
  }.with_indifferent_access

  AGENT_SR_APPROVAL_BUTTONS = %w(conversation_reply approval_approval_status).freeze
  REQUESTER_SR_AND_CHANGE_APPROVAL_BUTTONS = %w(approval_approval_status).freeze
  AGENT_CHANGE_APPROVAL_BUTTONS = %w(conversation_change_reply approval_approval_status).freeze

  def initialize(params:, approval_status:)
    @params = params
    @approval_status = approval_status
  end

  def call
    update_approval_details_card
    open_approval_completed_modal
  end

  private

  def update_approval_details_card
    return if home_tab_request?
    ServiceBot::Actions::SlackHooks.new(payload: update_card_payload).call
  end

  def open_approval_completed_modal
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: modal_template_params, template: :simple_message_modal).render
    }
  end

  def update_card_payload
    ServiceBot::Actions::HooksPayloadFactory.new(
      params: @params,
      template: response_template,
      template_params: template_params
    ).update_payload
  end

  def template_params
    {
      approval: Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail),
      meta:
        { buttons: buttons,
          approval_completed: true,
          approval_completed_message: I18n.t('integrations.slack_template.approval_completed', human_display_id: human_display_id, status: approval_status),
          user_handles: user_handles,
          planned_dates: ticket_planned_dates, approval_public_url: approval_public_url
        },
      message: I18n.t('integrations.slack_template.approval_completed', human_display_id: human_display_id, status: approval_status),
      show_view_all_button: show_view_all_button?,
      show_custom_fields_section: show_custom_fields_section?
    }
  end

  def modal_template_params
    {
      message: I18n.t('integrations.slack_template.approval_completed_already', human_display_id: human_display_id, status: approval_status),
      title: I18n.t("integrations.slack_template.#{APPROVAL_TYPE[action_id]}"),
      is_home_tab: home_tab_request?,
      filter_type: 'approvals',
      page: page
    }
  end

  def approval_status
    Itil::Approval.translate_status_by_key(@approval_status).downcase
  end

  def response_template
    case
    when approval_status.eql?('cancelled')
      :simple_message
    when approvable.is_a?(Helpdesk::Ticket)
      servicebot_sr_template
    else
      :change_approval
    end
  end

  def human_display_id
    @_human_display_id ||= approvable.human_display_id
  end

  def approvable
    @_approvable ||= approval.approvable
  end

  def buttons
    ServiceBot::Actions::ButtonsHelper.new(params: { approval: approval, ticket: approvable }).construct_buttons_list(buttons_list)
  end

  def home_tab_request?
    preserved_context['is_home_tab']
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
