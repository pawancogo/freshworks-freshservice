# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::SubmitHelpers
  def initialize(payload:)
    @payload = payload.with_indifferent_access
  end

  def call
    save_thread_id
    handle_context_switch_flow if Account.current.mee_slack_reactions_write? && scope_switch_data.present?
    post_ticket_created_confirmation_message_in_dm
    post_ticket_created_confirmation_message_in_group
    post_go_to_app_button_in_group
  end

  private

  def post_ticket_created_confirmation_message_in_dm
    if chatgpt_enabled?
      post_ticket_confirmation_message
      post_ticket_sync_message_in_dm_thread
    else
      ServiceBot::Actions::ConfirmationMessage.new(payload: confirmation_payload_dm).call
    end
  end

  def post_ticket_created_confirmation_message_in_group
    ServiceBot::Actions::PostMessage.new(payload: confirmation_payload_group).call
  end

  def confirmation_payload_group
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: channel_context,
      template: :simple_message,
      template_params: {message: message}
    ).channel_payload
  end

  def save_thread_id
    save_dm_thread_id
    save_slack_meta_info
  end

  def handle_context_switch_flow
    save_channel_thread_info
    post_emoji_in_channel_thread
    post_ticket_created_confirmation_message_in_group_to_dm
    BaseRedis.remove_key(reference_id)
  end

  def post_ticket_created_confirmation_message_in_group_to_dm
    ServiceBot::Actions::PostMessage.new(payload: confirmation_payload_group_to_dm).call
  end

  def confirmation_payload_group_to_dm
    ServiceBot::Actions::MessagePayloadFactory.new(
      context:
        @payload.merge({parent_group_id: scope_switch_data[:group_id],
                        group_thread_id: scope_switch_data[:group_thread_id]}),
      template: :simple_message,
      template_params: {
        message: message
      }
    ).channel_payload
  end

  def reference_id
    Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: private_metadata['conversation_id'] }
  end

  def post_emoji_in_channel_thread
    ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: emoji_payload, emoji_name: 'admission_tickets').call
  end

  def save_channel_thread_info
    servicebot_thread.update!(meta: merge_scope_switch_metadata(servicebot_thread.meta))
  end

  def servicebot_thread
    ServicebotThread.non_auto_ticket.find_by!(thread_id: thread_id, scope: "dm_scope")
  end

  def merge_scope_switch_metadata(meta)
    (meta || {}).merge(
      ext_channel_external_id: scope_switch_data[:ext_channel_id],
      channel_parent_thread_id: scope_switch_data[:group_thread_id]
    )
  end

  def emoji_payload
    {
      "slack_channel_id": scope_switch_data[:ext_channel_id],
      "parent_thread_id": scope_switch_data[:group_thread_id],
      "workspace_id": workspace_id(@payload)
    }
  end

  def scope_switch_data
    @scope_switch_data ||= begin
                             raw_value = fetch_scope_switch_redis_value
                             raw_value.is_a?(String) ? parse_json_string(raw_value) : nil
                           end
  end

  def parse_json_string(json_string)
    JSON.parse(json_string, symbolize_names: true)
  rescue JSON::ParserError, ArgumentError => e
    Rails.logger.error("JSON parse error: #{e.message} | Value: #{json_string.inspect}")
    nil
  end

  def fetch_scope_switch_redis_value
    BaseRedis.get_key(reference_id)
  end
  def slack_meta_info
    ServicebotThread.non_auto_ticket.find_by(thread_id: private_metadata['parent_thread_id'], scope: "#{scope.downcase}_scope")
  end

  def post_ticket_confirmation_message
    ServiceBot::Actions::PostMessage.new(payload: ticket_card_payload).call
  end

  def post_ticket_sync_message_in_dm_thread
    ServiceBot::Actions::PostMessage.new(payload: dm_thread_message_payload).call
  end

  def dm_thread_message_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: channel_context,
      template: :simple_message,
      template_params: { message: I18n.t('answer_bot.templates.dm_thread_message') }
    ).dm_payload
  end

  def save_dm_thread_id
    ServiceBot::MessageDeliveredHandler::Notification.new(params: { "channel_type": "SLACK", "item": { "ext_ch_msg_id": private_metadata['parent_thread_id'], "reference_id": ticket_reference_id[:reference_id] } }).call if dm_thread_support_enabled? && chatgpt_enabled?
  end

  def ticket_reference_id
    {
      reference_id: ServiceBot.thread_unique_ref_id(ticket.requester_id, ticket.display_id, 'ticket', 'dm')
    }
  end

  def save_slack_meta_info
    slack_meta_info.update!(meta:{realm_id: private_metadata['ext_channel_id'] })
  end

  def scope
    @payload['action_block']['scope']
  end
end
