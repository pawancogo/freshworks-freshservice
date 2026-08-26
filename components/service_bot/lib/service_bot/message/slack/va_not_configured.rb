# frozen_string_literal: true

class ServiceBot::Message::Slack::VaNotConfigured
  include ServiceBot::Message::Scope
  def initialize(params:)
    @params = params
  end

  def call
    post_va_not_configured
  end

  private

  def post_va_not_configured
    ServiceBot::Actions::PostMessage.new(payload: va_not_configured_payload).call
  end

  def va_not_configured_payload
    group_scope? ? payload.channel_payload : payload.dm_payload
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: channel_context,
      template: template
    )
  end

  def template
    group_scope? ? :va_not_configured_group : :va_not_configured_dm
  end

  def group_scope?
    @params[:group_id].present?
  end

  def channel_context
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
