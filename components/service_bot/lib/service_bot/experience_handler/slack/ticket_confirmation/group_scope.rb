# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::TicketConfirmation::GroupScope
  include ServiceBot::ExperienceHandler::Slack::TicketConfirmation::MessageHelper

  def initialize(payload:)
    @account = Account.current
    @payload = payload
  end

  def call
    save_thread_id && save_slack_meta_info if dm_thread_support? && emoji_support?
    post_ticket_create_message_in_channel
    post_ticket_confirmation_in_dm
    post_ticket_creation_feedback_in_dm
  end

  private

  def post_ticket_create_message_in_channel
    ServiceBot::Actions::PostMessage.new(payload: post_confirmation_payload).call
  end

  def post_go_to_app_button_in_group
    SidekiqWorker.enqueue(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: post_go_to_app_button_in_group_payload)
  end

  def ask_feedback_in_dm
    return unless ask_feedback?
    ServiceBot::Slack::AskFeedback.new(params: @payload).call
  end

  def post_ticket_creation_feedback_in_dm
    return if conversational_support_enabled?
    post_confirmation_message_dm
    ask_feedback_in_dm
    post_go_to_app_button_in_group
  end

  def post_ticket_confirmation_in_dm
    ServiceBot::Actions::PostMessage.new(payload: ticket_confirmation_thread_payload.dm_payload.merge(ticket_reference_id('dm'))).call
  end
end
