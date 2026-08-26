# frozen_string_literal: true

class ServiceBot::Message::Slack::Default
  def initialize(params:)
    @params = params
  end

  def call
    post_message
  end

  private

  def post_message
    return if skip_notify?
    ServiceBot::Actions::PostMessage.new(payload: message_payload).call
  end

  # this check is to avoid spamming slack error messages for Group scope, No Mention scenario.
  # If VA is not enabled/user not found, we want to send error messages only when bot is mentioned and skip error messages for every no mention.
  def skip_notify?
    group_scope? && @params[:event].eql?('MESSAGE_RECEIVED')
  end

  def message_payload
    group_scope? ? payload.channel_payload : payload.dm_payload
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context:  context,
      template: :simple_message,
      template_params: template_params
    )
  end

  def template_params
    { message: @params[:message] }
  end

  def group_scope?
    @params[:group_id].present?
  end

  def context
    {
      channel_message_id: @params[:channel_message_id],
      channel_thread_id: @params[:channel_thread_id],
      realm_workspace_id:  @params.dig(:client, :channel_unique_id),
      group_id: @params[:group_id],
      user_email: @params[:user_email],
      channel_type: 'slack'
    }
  end
end
