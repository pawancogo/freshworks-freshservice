# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Approval::Action::NotSaved
  include ServiceBot::ExperienceHandler::Slack::Approval::Action::ResponseHelper
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

  def initialize(params:)
    @params = params
  end

  def call
    open_notification_modal
  end

  private

  def open_notification_modal
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: template_params, template: :simple_message_modal).render
    }
  end

  def template_params
    {
      message: I18n.t('answer_bot.internal_server_error'),
      title: I18n.t("integrations.slack_template.#{APPROVAL_ACTIONS[action_id][:title]}")
    }
  end
end
