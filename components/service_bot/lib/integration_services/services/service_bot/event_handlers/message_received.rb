# frozen_string_literal: true

class IntegrationServices::Services::ServiceBot::EventHandlers::MessageReceived
  include IntegrationServices::Services::ServiceBot::EventHandlers::SessionHandler
  include ::ServiceBot::EventHandlers::CommonMethods
  include ::ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

  INTENT_PREFERENCES =
    {
      solution_articles_enabled: true,
      service_items_enabled: true
    }

  def initialize(input = {})
    @params = input[:params]
    @account = Account.current
    @workspace_id = @params.dig(:client, :channel_unique_id)
  end

  def call
    return if skip_advice?
    if va_ticket_reply?
      ::ServiceBot::VirtualAgentTicketReply.new(params: @params).call
    elsif agent_studio_enabled?
      advice_from_agent_studio_flow
    elsif virtual_agent_enabled?
      advice_from_freddy_flow
    else
      notify_va_not_configured
    end
  end

  private

  def advice_from_freddy_flow
    handle_session
    advice_from_freddy
  end

  def advice_from_agent_studio_flow
    return if skip_agent_studio_advice_for_thread_or_scope_switch?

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

  def channel_context
    {
      event_type: :message_received,
      scope: scope,
      channel_type: @params[:channel_type],
      user_email: user_email,
      channel_id: @params[:client][:channel_id],
      markdown_text: markdown_text,
      dm_thread_id: dm_thread_id,
      external_group_id: ext_conversation_id,
      realm_workspace_id: @params.dig(:client, :channel_unique_id)
    }.merge(freddy_channel_context_intent_preferences)
      .merge(group_source? ? group_channel_context : {}, threaded_conversations? ? threaded_conversations_context : {})
  end

  def freddy_channel_context_intent_preferences
    return {} if agent_studio_enabled?

    { intent_preferences: INTENT_PREFERENCES }
  end

  def ext_conversation_id
    @params[:ext_conversation_id]
  end

  def intent_preferences
    @account.virtual_agent_with_esm? ? va_intent_preferences : lower_plan_intent_preferences
  end

  def va_intent_preferences
    {
      smalltalk_enabled: true,
      static_actions_enabled: true,
      hybrid_response_enabled: true,
      hybrid_response_size: 10,
      chatgpt_enabled: chatgpt_enabled?,
      coversational_form_fill: chatgpt_enabled?,
      group_scope_multiturn_enabled: group_source? && multiturn_support? && chatgpt_enabled?,
      contains_attachment: @params.dig('message', 'content_parts').present? && chatgpt_enabled?,
      threaded_conversations_enabled: threaded_conversations?,
      agent_handover_flow_enabled: @account.mee_agent_live_handover?,
      common_search_threshold_enabled: @account.mee_va_common_search_threshold?,
      channel_form_filling_disabled: @account.mee_channel_form_filling_disabled?
    }
  end

  def chatgpt_enabled?
    (dm_source? || @account.conversational_support_in_slack_channel?) && @account.va_summarize_enabled?
  end

  def lower_plan_intent_preferences
    {
      static_actions_enabled: true,
      hybrid_response_enabled: false,
      smalltalk_enabled: false,
      solution_articles_enabled: false,
      service_items_enabled: false
    }
  end

  def source
    @_source ||= @params.dig(:metadata, :source)
  end

  def group_channel_context
    {
      channel_message_id: @params[:channel_message_id],
      channel_thread_id: @params[:channel_thread_id] || @params[:channel_message_id],
      group_id: @params[:group_id].to_s,
      group_parent_id: @params[:group_parent_id],
      group_whitelist_state: @params[:group_whitelist_state],
      channel_name: channel_name,
      ext_channel_id: @params.dig(:ext_conversation_id)
    }
  end

  def group_source?
    !dm_source?
  end

  # Source not received in msteams message received event
  def dm_source?
    source.eql?('DM') || @params[:group_id].blank?
  end

  # Below check is specific to slack no mentions scenario
  def skip_advice?
    return false if dm_source?
    # Skip thread replies only when none of multiturn / summarize / Agent Studio can handle them
    return true if group_source? && thread_message? && !(multiturn_support? || va_summarized? || agent_studio_enabled?)
    ::ServiceBot::MentionsHelper.new(params: @params).bot_mention_or_only_user_mention?
  end

  def query_text
    markdown_text.try(:gsub, ::ServiceBot::MESSAGE_FC_TAG_SEARCH_REGEX, '')&.squish
  end

  def scope
    dm_source? ? 'DM' : 'GROUP'
  end

  def user_email
    @params[:app_users].first[:profile][:profile_unique_id]
  end

  def thread_message?
    @params[:channel_thread_id].present?
  end

  def multiturn_support?
    @account.multiturn_support_in_slack_channel?
  end

  def va_summarized?
    @account.va_summarize_enabled?
  end

  def dm_thread_id
    @params[:channel_thread_id] || @params[:channel_message_id] if threaded_conversations?
  end

  def threaded_conversations?
    @_threaded_conversations ||= (@account.slack_dm_thread_support? && @account.va_summarize_enabled?) || agent_studio_enabled?
  end

  def threaded_conversations_context
    {
      is_parent_message: parent_message?
    }
  end

  def parent_message?
    @params[:channel_thread_id].blank?
  end

  def va_ticket_reply?
    @params.dig(:metadata, :source).eql?('DM') && threaded_conversations? && @account.servicebot_threads.non_auto_ticket.where(thread_id:  @params[:channel_thread_id]).where('scope = ? OR scope IS NULL', '1').first
  end

  def channel_name
    ::ServiceBot::Slack::ChannelName.new(params: @params).call
  end

  def agent_studio_enabled?
    @_agent_studio_enabled ||= chat_ai_agent_deployed_in_account_level?
  end
end
