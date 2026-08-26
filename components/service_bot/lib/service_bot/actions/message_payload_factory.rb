# frozen_string_literal: true

class ServiceBot::Actions::MessagePayloadFactory
  include ServiceBot::Collaboration::MessagePayload
  # where
  # for Group scope
  # @context = {
  #   channel_thread_id: 1234, # (not required if channel_message_id is passed)
  #   channel_message_id: 1234, # (not required if channel_thread_id is passed)
  #   group_id: 1234, # required in group scope only
  #   channel_type: 'slack'
  # }

  # for DM scope
  # @context = {
  #   user_email: 'sample@freshservice.com', # required in dm scope only
  #   channel_type: 'slack'
  # }

  def initialize(context: {}, template:, template_params: {}, attachment: {})
    @template_params = template_params
    @context = context
    @template = template
    @attachment = attachment
  end

  def channel_payload
    payload = {
      is_markdown: false,
      body: body,
      realm: realm,
      realm_thread_id: parent_thread_id,
      realm_workspace_id: @context.dig(:realm_workspace_id) || @context.dig(:channel_unique_id),
      group_id: @context[:parent_group_id] || @context[:group_id],
      reference_id: @context[:reference_id]
    }
    payload[:act_as] = @context[:act_as] if @context[:act_as]
    payload[:stream_id] = @context[:stream_id] if @context[:stream_id] && group_streaming_allowed?
    payload
  end

  def channel_ephemeral_payload
    payload = {
      "is_markdown": false,
      "visible_to": @context[:user_email],
      "body": body,
      "realm": realm,
      "realm_thread_id": parent_thread_id,
      "realm_workspace_id": @context.dig(:realm_workspace_id) || @context.dig(:channel_unique_id),
      "group_id": @context[:group_id],
      "reference_id": @context[:reference_id]
    }
    payload[:stream_id] = @context[:stream_id] if @context[:stream_id] && group_streaming_allowed?
    payload
  end

  def dm_payload
    payload = {
      "is_markdown": false,
      "body": body,
      "realm": realm,
      "realm_workspace_id": @context.dig(:realm_workspace_id) || @context.dig(:channel_unique_id),
      "user_email": @context[:user_email],
      "realm_thread_id": @context[:dm_thread_id],
      "reference_id": @context[:reference_id]
    }
    payload[:stream_id] = @context[:stream_id] if @context[:stream_id] && dm_streaming_allowed?
    payload
  end

  def attachment_dm_payload
    {
      "is_markdown": false,
      "realm": realm,
      "user_email": @context[:user_email],
      "attachment": @attachment
    }
  end

  def teams_dm_payload
    payload = {
      "is_markdown": true,
      "body": body,
      "realm": realm,
      "act_as": "bot"
    }
    payload[:reference_id] = @context[:reference_id] if @context[:reference_id].present?
    if Account.current.mee_msteams_copilot_dm? && group_chat_conversation?
      payload[:realm_group_chat_id] = @context[:ext_conversation_id]
    else
      payload[:user_email] = @context[:user_email]
    end
    payload
  end

  def teams_streaming_payload
    ref = @context[:reference_id].presence || @context[:fs_request_id].presence
    payload = {
      "is_markdown": true,
      "body": body_with_stream_info,
      "realm": realm,
      "act_as": "bot"
    }
    payload[:reference_id] = ref if ref.present?
    if Account.current.mee_msteams_copilot_dm? && group_chat_conversation?
      payload[:realm_group_chat_id] = @context[:ext_conversation_id]
    else
      payload[:user_email] = @context[:user_email]
    end
    payload
  end

  def teams_channel_payload
    payload = {
      "is_markdown": true,
      "body": body,
      "realm": realm,
      "realm_thread_id": parent_thread_id,
      "group_id": @context[:group_id],
      "act_as": "bot"
    }
    payload[:reference_id] = @context[:reference_id] if @context[:reference_id].present?
    payload
  end

  def task_fetch_payload
    {
      "type": "task",
      "view": {
        "task": {
          "value": {
            "title": @template_params[:title],
            "height": @template_params[:height],
            "width": @template_params[:width],
            "card": {
              "contentType": "application/vnd.microsoft.card.adaptive",
              "content": render_block_kit
            }
          },
          "type": "continue"
        },
        "responseType": "task"
      }
    }
  end

  def iframe_payload
    {
      "type": "task",
      "view": {
        "task": {
          "value": {
            "title": @template_params[:title].to_s,
            "height": 'large',
            "width": 'medium',
            "url": @template_params[:link]
          },
          "type": "continue"
        },
        "responseType": "task"
      }
    }
  end

  def update_card_payload
    {
      "type": "AdaptiveCardUpdate",
      "viewId": @template_params[:view_id].to_s,
      "view": {
        "cards": [ render_block_kit ]
      }
    }
  end

  def card_response_payload
    {
      "type": "AdaptiveCard",
      "view": {
        "cards": [ render_block_kit ]
      }
    }
  end

  # Synchronous Experience API response body for Google Chat (raw card JSON from SlackBlockKitBuilder).
  def gchat_experience_response
    render_block_kit
  end

  private

  def parent_thread_id
    @context[:group_thread_id] || @context[:channel_thread_id] || @context[:channel_message_id]
  end

  def body
    { realm.upcase => render_block_kit }
  end

  def body_with_stream_info
    {
      realm.upcase => render_block_kit.merge(
        "entity_type" => "STREAM_ENTITY",
        "entities" => [stream_entity]
      )
    }
  end

  def stream_entity
    {
      "type" => "streaminfo",
      "streamType" => "final",
      "streamSequence" => 6,
      "streamId" => @context[:stream_id]
    }.compact
  end

  def realm
    @_realm ||= @context[:channel_type].downcase
  end

  def render_block_kit
    SlackBlockKitBuilder.render(params: @template_params, template: @template)
  end

  def group_chat_conversation?
    @context[:ext_conversation_type] == 'groupChat' && @context[:ext_conversation_id].present?
  end

  def dm_streaming_allowed?
    return true if gchat_realm?
    Account.current.mee_slack_streaming? || Account.current.chat_ai_agent_studio_enabled?
  end

  def group_streaming_allowed?
    return true if gchat_realm?
    Account.current.slack_group_streaming?
  end

  def gchat_realm?
    realm == 'gchat'
  end
end
