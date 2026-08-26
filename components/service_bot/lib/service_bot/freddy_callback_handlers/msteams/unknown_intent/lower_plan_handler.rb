# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent::LowerPlanHandler
  include ServiceBot::Message::Scope

  def initialize(params:)
    @params = params
  end

  def call
    dm_scope? ? post_error_message_in_dm : post_error_message_in_group
  end

  private

  def post_error_message_in_dm
    ServiceBot::Actions::V1::PostMessage.new(payload: dm_payload).call
  end

  def dm_payload
    ServiceBot::Message::PayloadFactory.new(values: message, type: :text, to: ServiceBot.email_from_params(@params), params: @params).call
  end

  def post_error_message_in_group
    ServiceBot::Actions::PostMessage.new(payload: group_payload).call
  end

  def group_payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: @params[:channel_context],
      template: :simple_message_msteams,
      template_params: { message: message, weight: 'Lighter' }
    ).teams_channel_payload
  end

  def message
    I18n.t('answer_bot.restricted_agent_message')
  end
end
