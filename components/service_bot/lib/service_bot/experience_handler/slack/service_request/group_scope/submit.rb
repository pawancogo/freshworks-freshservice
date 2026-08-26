# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::SubmitHelpers

  def initialize(payload:)
    @payload = payload.with_indifferent_access
  end

  def call
    save_thread_id
    handle_context_switch_flow if Account.current.mee_slack_reactions_write? && scope_switch_data.present?
    if multi_turn_support_enabled?
      post_ticket_created_confirmation_message_in_group
      post_ticket_confirmation_card_in_dm
    else
      post_ticket_created_confirmation_message_in_dm
      post_ticket_created_confirmation_message_in_group
      post_go_to_app_button_in_group
    end
  end

  private

  def post_ticket_created_confirmation_message_in_dm
    ServiceBot::Actions::ConfirmationMessage.new(payload: confirmation_payload_dm).call
  end

  def save_thread_id
    save_dm_thread_id
    save_slack_meta_info
  end

  def channel_dm_condition?
    ( private_metadata['ext_parent_channel_id'].present? && (private_metadata['ext_parent_channel_id'] != private_metadata['ext_channel_id']))
  end

  def reference_id
    Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: private_metadata['conversation_id'] }
  end

  def post_emoji_in_channel_thread
    ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: emoji_payload, emoji_name: 'admission_tickets').call
  end

  def handle_context_switch_flow
    save_channel_thread_info
    post_emoji_in_channel_thread
    BaseRedis.remove_key(reference_id)
  end

  def save_channel_thread_info
    servicebot_thread.update!(meta: merge_scope_switch_metadata(servicebot_thread.meta))
  end

  def servicebot_thread
    ServicebotThread.non_auto_ticket.find_by!(thread_id: thread_id, scope: "#{scope}_scope")
  end

  def merge_scope_switch_metadata(meta)
    (meta || {}).merge(
      ext_channel_external_id: private_metadata['ext_parent_channel_id'],
      channel_parent_thread_id: private_metadata['group_thread_id']
    )
  end

  def emoji_payload
    {
      "slack_channel_id": private_metadata['ext_parent_channel_id'],
      "parent_thread_id": private_metadata['group_thread_id'],
      "workspace_id": workspace_id(@payload)
    }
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
    ServicebotThread.non_auto_ticket.find_by!(thread_id: private_metadata['parent_thread_id'], scope: "#{scope}_scope")
  end

  def save_slack_meta_info
    slack_meta_info.update!(meta:{realm_id: private_metadata['ext_channel_id'] })
  end

  def save_dm_thread_id
    ServiceBot::MessageDeliveredHandler::Notification.new(params: { "channel_type": "SLACK", "item": { "ext_ch_msg_id": private_metadata['parent_thread_id'], "reference_id": ticket_reference_id[:reference_id] } }).call
  end

  def ticket_reference_id
    {
      reference_id: ServiceBot.thread_unique_ref_id(ticket.requester_id, ticket.display_id, 'ticket', scope)
    }
  end

  def scope
    channel_dm_condition? ? 'dm' : 'group'
  end

  def post_ticket_confirmation_card_in_dm
    ServiceBot::Actions::PostMessage.new(payload: ticket_card_payload).call
  end
end
