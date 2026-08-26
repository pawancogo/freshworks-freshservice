# frozen_string_literal: true
class ServiceBot::ExperienceHandler::AskAdviceFromFreddy
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
  def initialize(params:)
    @params = params
  end

  def call
    ask_advice_from_freddy
  end

  private

  def ask_advice_from_freddy
    IntegrationServices::Services::Freddy::Advice.new(payload: payload.merge(query_text), params: @params).call
  end

  def payload
    chatgpt_supported_actions? ? payload_with_chatgpt_preference : advice_payload
  end

  def chatgpt_supported_actions?
    @params.dig(:action_block, :scope).in?(%w(DM personal)) || slack_conversation_support_in_channel_enabled? || teams_conversation_support_in_channel_enabled?
  end

  def query_text
    {
      query_text: @params.dig(:action_block, :payload, :value, :query_text) || button_action_value['query_text']
    }
  end

  def advice_payload
    @_advice_payload ||= ServiceBot::AdvicePayload.new(params: @params).call
  end

  def payload_with_chatgpt_preference
    advice_payload.deep_merge(
      intent_preferences: {
        chatgpt_enabled: chatgpt_enabled?,
        coversational_form_fill: chatgpt_enabled?
      }
    )
  end

  def chatgpt_enabled?
    Account.current.va_summarize_enabled?
  end

  def slack_conversation_support_in_channel_enabled?
    @params[:channel_type].eql?('SLACK') && Account.current.conversational_support_in_slack_channel?
  end

  def teams_conversation_support_in_channel_enabled?
    @params[:channel_type].eql?('MS_TEAMS') && Account.current.conversational_support_in_msteams_channel?
  end
end
