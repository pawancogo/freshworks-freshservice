# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent::Dm
  include ServiceBot::Message::PayloadTypeResolver

  def initialize(params:)
    @params = params
  end

  def call
    post_smalltalk
  end

  private

  def post_smalltalk
    Account.current.msteams_v2_account? ? post_v2_message : post_v1_message
  end

  def post_v1_message
    ServiceBot::Actions::V1::PostMessage.new(payload: v1_payload).call
  end

  def post_v2_message
    ServiceBot::Actions::PostMessage.new(payload: v2_payload).call
  end

  def v1_payload
    ServiceBot::Message::PayloadFactory.new(values: message, type: :text, to: ServiceBot.email_from_params(@params), params: @params).call
  end

  def v2_payload
    if Account.current.mee_msteams_streaming?
      dm_or_streaming_payload(template: :simple_message_msteams, template_params: { message: message, weight: 'Default' })
    else
      ServiceBot::Actions::MessagePayloadFactory.new(
        context: @params[:channel_context],
        template: :simple_message_msteams,
        template_params: { message: message, weight: 'Default' }
      ).teams_dm_payload
    end
  end

  def message
    @params[:responses].first[:message_text].gsub("\n", "\n\n")
  end
end
