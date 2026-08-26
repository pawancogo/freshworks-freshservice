# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Approval::Action::Success
  include ServiceBot::ExperienceHandler::Slack::ApprovalFinder
  include ServiceBot::Slack::Notifications::Dm::ApprovalNotificationResponseHelper
  include ServiceBot::ExperienceHandler::Slack::Approval::Action::ResponseHelper
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  include ServiceBot::ExperienceHandler::Slack::HomeTabMetadata

  def initialize(params:)
    @params = params
  end

  def call
    update_approval_details_card
    open_notification_modal
  end

  private

  def update_approval_details_card
    return if home_tab_request?
    ServiceBot::Actions::SlackHooks.new(payload: update_payload).call
  end

  def update_payload
    ServiceBot::Actions::HooksPayloadFactory.new(
      params: @params,
      template: template,
      template_params: template_params
    ).update_payload
  end

  def template_params
    message = APPROVAL_ACTIONS[action_id][:action].eql?(:approved) ? "✅ #{approval_message}" : "❌ #{approval_message}"
    {
      approval: approval_info,
      meta:
        {
          buttons: buttons,
          approval_completed: true,
          approval_completed_message: message,
          user_handles: user_handles,
          planned_dates: ticket_planned_dates, approval_public_url: approval_public_url
        },
      show_view_all_button: show_view_all_button?,
      show_custom_fields_section: show_custom_fields_section?
    }
  end

  def open_notification_modal
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: modal_template_params, template: :simple_message_modal).render
    }
  end

  def modal_template_params
    {
      message: approval_message,
      title: I18n.t("integrations.slack_template.#{APPROVAL_ACTIONS[action_id][:title]}"),
      is_home_tab: home_tab_request?,
      filter_type: 'approvals',
      page: page
    }
  end

  def approval_message
    I18n.t("integrations.slack_template.#{APPROVAL_ACTIONS[action_id][:success_message]}", human_display_id: human_display_id)
  end
end
