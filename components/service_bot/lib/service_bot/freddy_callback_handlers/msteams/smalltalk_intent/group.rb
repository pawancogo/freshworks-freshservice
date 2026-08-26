# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent::Group
  def initialize(params:)
    @params = params
  end

  def call
    post_smalltalk
  end

  private

  def post_smalltalk
    ServiceBot::Actions::PostMessage.new(payload: smalltalk_channel_payload).call
  end

  def smalltalk_channel_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :text_message,
      template_params: { message: message, weight: "Default" }
    ).teams_channel_payload
  end

  def message
    @params[:responses].first[:message_text].gsub("\n", "\n\n")
  end
end
