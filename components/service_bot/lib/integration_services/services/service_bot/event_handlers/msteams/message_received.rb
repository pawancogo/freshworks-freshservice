# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class IntegrationServices::Services::ServiceBot::EventHandlers::Msteams::MessageReceived
  include IntegrationServices::Services::ServiceBot::EventHandlers::SessionHandler
  include ::ServiceBot::EventHandlers::CommonMethods
  include ::ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

  INTENT_PREFERENCES =
    {
      solution_articles_enabled: true,
      service_items_enabled: true
    }

  GROUP_COMMANDS = ["associate", "dissociate", "reassociate", "fetch group tickets", "fetch tickets"]

  def initialize(input = {})
    @params = input[:params]
    @account = Account.current
    @application = input[:application]
    @workspace_id = @params.dig(:client, :channel_unique_id)
  end

  def call
    return if skip_advice?
    if group_source? && GROUP_COMMANDS.any? { |action| sanitized_query_text.casecmp?(action) }
      ::ServiceBot::Message::Msteams::GroupChannelMessageHandler.new(params: @params, query_text: sanitized_query_text).call
    elsif agent_studio_enabled?
      advice_from_agent_studio_flow
    else
      advice_from_freddy_flow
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
      query_text: sanitized_query_text,
      intent_preferences: intent_preferences,
      channel_context: channel_context
    }.merge(multi_modal_fields)
  end

  def channel_context
    context = {
      event_type: event_type,
      scope: scope,
      channel_type: @params[:channel_type],
      user_email: user_email,
      channel_id: @params[:client][:channel_id],
      channel_unique_id: @params[:client][:channel_unique_id],
      ext_conversation_type: @params[:ext_conversation_type],
      ext_conversation_id: @params[:ext_conversation_id]
    }
    context[:intent_preferences] = INTENT_PREFERENCES unless agent_studio_enabled?
    context = context.merge(group_source? ? group_channel_context : {})
    context
  end

  def intent_preferences
    (@account.virtual_agent_with_esm? && ml_suggestions?) ? va_intent_preferences : lower_plan_intent_preferences
  end

  def va_intent_preferences
    {
      smalltalk_enabled: true,
      static_actions_enabled: true,
      hybrid_response_enabled: ml_suggestions?,
      hybrid_response_size: 10,
      chatgpt_enabled: chatgpt_enabled?,
      coversational_form_fill: conversational_form_filling?,
      service_items_enabled: ml_suggestions?,
      solution_articles_enabled: ml_suggestions?,
      group_scope_multiturn_enabled: group_source? && conversational_form_filling?,
      contains_attachment: @params.dig('message', 'attachments').present? && chatgpt_enabled?,
      threaded_conversations_enabled: threaded_conversations?
    }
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

  def ml_suggestions?
    @application.configs.dig(:inputs, 'ml_suggestions')
  end

  def group_channel_context
    {
      channel_message_id: @params[:channel_message_id],
      channel_thread_id: @params[:channel_thread_id],
      group_id: @params[:group_id].to_s,
      group_parent_id: @params[:group_parent_id]
    }.merge(threaded_conversations? ? threaded_conversations_context : {})
  end

  def group_source?
    !dm_source?
  end

  # Source not received in msteams message received event
  def dm_source?
    @params[:group_id].blank?
  end

  def sanitized_query_text
    @sanitized_query_text ||= ::ServiceBot::sanitize(@params.dig(:message, :content, :text))
  end

  def query_text
    sanitized_query_text
  end

  def scope
    dm_source? ? 'DM' : 'GROUP'
  end

  def user_email
    @account.msteams_v2_account? ? User.current.email : @params[:app_users].first.dig(:profile, :profile_unique_id)
  end

  def chatgpt_enabled?
    (dm_source? || conversational_support?) && ml_suggestions? && Account.current.va_summarize_enabled?
  end

  def conversational_form_filling?
    chatgpt_enabled? && Account.current.msteams_v2_account?
  end

  def event_type
    (dm_source? || no_mention?) ? :message_received : :app_mention
  end

  def no_mention?
    @account.conversational_support_in_msteams_channel? && !@params[:is_bot_mentioned]
  end

  # Below check is specific to msteams no mentions scenario
  def skip_advice?
    return false if dm_source? || @params[:is_bot_mentioned]
    # Skip thread replies only when neither Teams conversational support nor Agent Studio is enabled
    return true if group_source? && thread_message? && !(conversational_support? || agent_studio_enabled?)
    ::ServiceBot::MentionsHelper.new(params: @params).other_bot_mention_or_only_user_mention?
  end

  def conversational_support?
    @account.conversational_support_in_msteams_channel?
  end

  def thread_message?
    !parent_message?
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
    return @_is_parent_message if defined?(@_is_parent_message)
    @_is_parent_message = dm_source_message? || @params.dig(:channel_thread_id).eql?(@params.dig(:channel_message_id))
  end

  # If the message is from a DM source, we consider it as child message as we don't have a threads in Msteams DMs
  def dm_source_message?
    dm_source? ? false : nil
  end

  def agent_studio_enabled?
    @_agent_studio_enabled ||= chat_ai_agent_deployed_in_account_level?
  end

  def product_ticket_id
    if group_source?
      @params.dig(:channel_thread_id) || @params.dig(:channel_message_id)
    else
      "#{@account.id}_#{User.current.id}"
    end
  end
end
