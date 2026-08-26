# frozen_string_literal: true

class IntegrationServices::Services::ServiceBot::EventHandlers::AppMention
  include IntegrationServices::Services::ServiceBot::EventHandlers::SessionHandler
  include ::ServiceBot::EventHandlers::CommonMethods
  include ::ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

  INTENT_PREFERENCES =
    {
      solution_articles_enabled: true,
      service_items_enabled: true
    }

  HYBRID_RESPONSE_SIZE = 10

  def initialize(input = {})
    @params = input[:params]
    @application = input[:application]
    @account = Account.current
    @workspace_id = @params.dig(:client, :channel_unique_id)
  end

  def call
    if agent_studio_enabled?
      advice_from_agent_studio_flow
    elsif virtual_agent_enabled?
      handle_session
      advice_from_freddy
    else
      notify_va_not_configured
    end
  end

  private

  def advice_from_agent_studio_flow
    if active_agent_channel_instance_mapping_exists?
      handle_session
      advice_from_agent_studio
    else
      notify_va_not_configured
    end
  end

  def payload
    {
      query_text: query_text,
      intent_preferences: intent_preferences,
      channel_context: channel_context
    }.merge(multi_modal_fields)
  end

  def intent_preferences
    @account.virtual_agent_with_esm? ? va_intent_preferences : lower_plan_intent_preferences
  end

  def va_intent_preferences
    {
      chatgpt_enabled: chatgpt_enabled?,
      coversational_form_fill: chatgpt_enabled?,
      smalltalk_enabled: true,
      static_actions_enabled: true,
      hybrid_response_enabled: true,
      hybrid_response_size: HYBRID_RESPONSE_SIZE,
      group_scope_multiturn_enabled: @account.multiturn_support_in_slack_channel? && chatgpt_enabled?,
      contains_attachment: @params.dig('message', 'content_parts').present? && chatgpt_enabled?,
      threaded_conversations_enabled: threaded_conversations?,
      agent_handover_flow_enabled: @account.mee_agent_live_handover?,
      common_search_threshold_enabled: @account.mee_va_common_search_threshold?,
      channel_form_filling_disabled: @account.mee_channel_form_filling_disabled?
    }
  end

  def lower_plan_intent_preferences
    {
      static_actions_enabled: true,
      smalltalk_enabled: false,
      service_items_enabled: false,
      solution_articles_enabled: false
    }
  end

  def channel_context
    context = {
      event_type: :app_mention,
      channel_message_id: @params[:channel_message_id],
      channel_thread_id: @params[:channel_thread_id] || @params[:channel_message_id],
      realm_workspace_id: @params.dig(:client, :channel_unique_id),
      group_id: @params[:group_id],
      scope: 'GROUP',
      channel_type: @params[:channel_type],
      channel_id: @params[:client][:channel_id],
      markdown_text: markdown_text,
      group_whitelist_state: @params[:group_whitelist_state],
      channel_name: channel_name,
      ext_channel_id: @params.dig(:ext_conversation_id)
    }
    context[:intent_preferences] = INTENT_PREFERENCES unless agent_studio_enabled?
    context.merge!(threaded_conversations_context) if threaded_conversations?
    context
  end

  def query_text
    ::ServiceBot.sanitize_all(@params.dig(:message, :content, :markdown_text))
  end

  def notify_va_not_configured
    SidekiqWorker.enqueue(::ServiceBot::Message::NotificationsWorker, channel_context.merge(handler: :va_not_configured))
  end

  def chatgpt_enabled?
    @account.conversational_support_in_slack_channel? && @account.va_summarize_enabled?
  end

  def threaded_conversations?
    (@account.slack_dm_thread_support? && @account.va_summarize_enabled?) || agent_studio_enabled?
  end

  def threaded_conversations_context
    {
      is_parent_message: parent_message?
    }
  end

  def parent_message?
    @params[:channel_thread_id].blank?
  end

  def channel_name
    ::ServiceBot::Slack::ChannelName.new(params: @params).call
  end

  def group_source?
    true
  end

  def agent_studio_enabled?
    @_agent_studio_enabled ||= chat_ai_agent_deployed_in_account_level?
  end
end
