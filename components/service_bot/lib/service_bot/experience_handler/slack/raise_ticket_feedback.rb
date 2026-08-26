# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::RaiseTicketFeedback
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

  def initialize(params:)
    @params = params
  end

  def call
    update_with_thanks_message_in_dm
    send_feedback_to_freddy
  end

  private

  def update_with_thanks_message_in_dm
    ServiceBot::Actions::SlackHooks.new(payload: updated_payload).call
  end
  def send_feedback_to_freddy
    ServiceBot::Freddy::Feedback.new(trace_id: radio_button_value['trace_id'], params: feedback_params, property: :why_not_helpful).call
  end

  def feedback_params
    { event_source: ServiceBot::EVENT_SOURCE[:slack]}.merge(radio_button_value).with_indifferent_access
  end

  def updated_payload
    ServiceBot::Actions::HooksPayloadFactory.new(
    params: @params,
    template: :thanks_for_feedback
    ).update_payload
  end
end
