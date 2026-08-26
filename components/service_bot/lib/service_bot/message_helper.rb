# frozen_string_literal: true
module ServiceBot::MessageHelper
  include ServiceBot::Helpers::ResponseHelper
  include ServiceBot::Constants
  include ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

  def process_request(params)
    @channel_params = params
    event_type = params.dig('event')
    process_connection_message and return if APP_CONNECTED.eql? event_type
    message_type = params.dig('message', 'content', 'type')
    if (INTERACTIVE_CONTENT_TYPE.eql? message_type) && !freddy_advice_payload.freddy_ui_action?
      process_interactive_message
    elsif chat_ai_agent_deployed_in_account_level?
      advice_from_agent_studio
    else
      ask_advice_from_freddy
    end
  end

  private

  def process_interactive_message
    params[:account_id] = Account.current.id
    SidekiqWorker.enqueue(ServiceBot::InlineResponder, params)
  end
  alias :process_connection_message :process_interactive_message

  def ask_advice_from_freddy
    IntegrationServices::Services::Freddy::Advice.new(payload: payload, params: params).call
  end

  def advice_from_agent_studio
    IntegrationServices::Services::A3::Advice.new(payload: a3_advice_payload).call
  end

  def a3_advice_payload
    IntegrationServices::Services::A3::AdvicePayloadBuilder.new(
      params: @channel_params.with_indifferent_access,
      channel_context: channel_context,
      is_parent_message: false,
      query_text: @channel_params.dig('message', 'content', 'text'),
      product_ticket_id: product_ticket_id
    ).build
  end

  def product_ticket_id
    "#{Account.current.id}_#{User.current.id}"
  end

  def freddy_advice_payload
    @_freddy_advice_payload ||= ServiceBot::FreddyAdvicePayload.new(params: params, channel_context: channel_context)
  end

  def channel_context
    {
      event_type: :message_received,
      scope: 'DM',
      channel_type: params[:channelType],
      channel_id: params[:client][:channelId],
      user_email: params.dig(:appUser, :profile, :profileUniqueId)
    }
  end

  def payload
    chatgpt_supported_actions? ? payload_with_chatgpt_preference : advice_payload
  end

  def chatgpt_supported_actions?
    !freddy_advice_payload.freddy_ui_action? || advice_payload[:ui_action].eql?('search_solution_article')
  end

  def advice_payload
    freddy_advice_payload.call
  end

  def payload_with_chatgpt_preference
    advice_payload.deep_merge(intent_preferences: {
      chatgpt_enabled: chatgpt_enabled?,
                                                    coversational_form_fill: conversational_form_filling? })
  end

  def chatgpt_enabled?
    FreddyConfigs.va_summary_enabled? && Account.current.servicebot_chatgpt?
  end

  def conversational_form_filling?
    chatgpt_enabled? && Account.current.msteams_v2_account?
  end
  def workspace_id(data_source)
    return nil unless data_source
    data_source.dig('client', 'channel_unique_id') || data_source.dig(:client, :channel_unique_id) || data_source[:workspace_id] || data_source.dig('channel_context', 'channel_unique_id')
  end
end
