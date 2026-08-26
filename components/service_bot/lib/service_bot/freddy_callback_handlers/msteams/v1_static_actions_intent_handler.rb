# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::V1StaticActionsIntentHandler
  def initialize(params:)
    @params = params
  end

  def call
    post_static_actions_response_to_channels
  end

  private

  def post_static_actions_response_to_channels
    ServiceBot::Actions::V1::PostMessage.new(payload: static_actions_payload).call
  end

  def static_actions_payload
    message = user_response_from_intent
    ServiceBot::MessageBlueprint.render_as_hash(message, view: message.blueprint_view).to_json
  end

  def user_response_from_intent
    intent = ServiceBot::IntentFactory.build(:static_actions, intent_params_values, @params[:query_text])
    response_data = intent.build_response
    raw_message = ServiceBot::ChannelMessage.new(@params)
    raw_message.add_response_data(response_data)
    raw_message
  end

  def intent_params_values
    @params[:responses][0].slice(:intent_meta).merge(message: @params[:responses][0][:message_text], conversation_id: @params[:conversation_id])
  end
end
