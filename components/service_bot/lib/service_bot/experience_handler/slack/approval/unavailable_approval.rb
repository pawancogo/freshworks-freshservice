# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Approval::UnavailableApproval
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::ExperienceHandler::Slack::HomeTabMetadata

  APPROVAL_TYPE = {
    FS_SERVICE_BOT_SLACK_OPEN_APPROVE_MODAL_IN_DM: 'approval_approve',
    FS_SERVICE_BOT_SLACK_OPEN_REJECT_MODAL_IN_DM: 'approval_reject'
  }.with_indifferent_access

  def initialize(params: , archived_approval: false)
    @params = params
    @archived_approval = archived_approval
  end

  def call
    update_approval_card
    open_approval_not_found_modal
  end

  private

  def update_approval_card
    return if home_tab_request?
    ServiceBot::Actions::SlackHooks.new(payload: updated_payload).call
  end

  def open_approval_not_found_modal
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: template_params, template: :simple_message_modal).render
    }
  end

  def updated_payload
    ServiceBot::Actions::HooksPayloadFactory.new(
      params: @params,
      template: :simple_message,
      template_params: template_params
    ).update_payload
  end

  def template_params
    {
      message: I18n.t("answer_bot.#{@archived_approval ? 'cant_perform_action_on_archived_ticket' : 'approval_unavailable'}"),
      title: I18n.t("integrations.slack_template.#{APPROVAL_TYPE[action_id]}"),
      is_home_tab: home_tab_request?,
      filter_type: 'approvals',
      page: page
    }
    end

  def home_tab_request?
    preserved_context['is_home_tab']
  end
end
