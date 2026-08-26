# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      module TicketConfirmation
        class DmScope
  include ServiceBot::ExperienceHandler::Slack::TicketConfirmation::MessageHelper

  def initialize(payload:)
    @account = Account.current
    @payload = payload.with_indifferent_access
  end

  def call
    conversational_support_enabled? ? post_conversational_ticket_confirmation_message : post_ticket_card_and_ask_feedback
  end

  private

  def post_conversational_ticket_confirmation_message
    handle_dm_thread_flow if dm_thread_support? && emoji_support?
    post_confirmation_message_in_dm
    post_ticket_sync_message_in_dm_thread if dm_thread_support?
    handle_context_switch_flow if context_switch?
  end

  def handle_dm_thread_flow
    save_thread_id
    save_slack_meta_info
  end

  def handle_context_switch_flow
    post_confirmation_message_in_channel
    save_channel_thread_info
    post_emoji_in_channel_thread if meta_data_context['ext_channel_id'].present?
  end

  def post_ticket_card_and_ask_feedback
    post_confirmation_message_dm
    ask_feedback
  end

  def ask_feedback
    return unless ask_feedback?
    ServiceBot::Slack::AskFeedback.new(params: @payload).call
  end

  def post_confirmation_message_in_dm
    ServiceBot::Actions::PostMessage.new(payload: ticket_confirmation_thread_payload.dm_payload).call
  end

  def post_confirmation_message_in_channel
    ServiceBot::Actions::PostMessage.new(payload: conversation_payload.channel_payload).call
  end

  def conversation_payload(show_divider: false)
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: context,
      template: :simple_message_with_button,
      template_params: template_params.merge(show_divider: show_divider)
    )
  end

  def post_ticket_sync_message_in_dm_thread
    ServiceBot::Actions::PostMessage.new(payload: dm_thread_message_payload).call
  end

  def dm_thread_message_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: context,
      template: :simple_message,
      template_params: { message: I18n.t('answer_bot.templates.dm_thread_message') }
    ).dm_payload
  end

  def context_switch?
    meta_data_context['parent_thread_id'].present?
  end

  def post_emoji_in_channel_thread
    ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: emoji_payload, emoji_name: 'admission_tickets').call
  end

  def emoji_payload
    {
      "slack_channel_id": meta_data_context['ext_channel_id'],
      "parent_thread_id": meta_data_context['parent_thread_id'],
      "workspace_id": workspace_id
    }
  end

  def workspace_id
    @payload.dig('client', 'channel_unique_id')
  end

  def save_channel_thread_info
    servicebot_thread.update!(meta: updated_meta_data(servicebot_thread.meta))
  end

  def servicebot_thread
    ServicebotThread.find_by!(thread_id: thread_id, scope: "#{scope.downcase}_scope")
  end

  def updated_meta_data(meta)
    (meta || {}).merge(
      ext_channel_external_id: meta_data_context['ext_channel_id'],
      channel_parent_thread_id: meta_data_context['parent_thread_id']
    )
  end
        end
      end
    end
  end
end
