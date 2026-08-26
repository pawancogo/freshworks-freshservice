# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Msteams::Approval::UnavailableApproval
  include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
  def initialize(params:)
    @params = params
  end

  def call
    update_approval_card
    approval_not_found_popup_response
  end

  private

  def update_approval_card
    ServiceBot::Actions::TeamsHooks.new(payload: update_payload).call
  end

  def approval_not_found_popup_response
    ServiceBot::Actions::MessagePayloadFactory.new(template_params: template_params, template: :_error_card).task_fetch_payload
  end

  def update_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: dm_context,
      template: :error_card,
      template_params: template_params.merge(hide_button: true),
    ).teams_dm_payload.merge(view_id: view_id)
  end

  def template_params
    {
      message: I18n.t('answer_bot.approval_unavailable'),
      view_id: view_id,
      width: 'small'
    }
  end

  def dm_context
    { user_email: email_id, channel_type: @params[:channel_type].downcase }
  end
end
