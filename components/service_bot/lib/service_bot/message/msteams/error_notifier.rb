# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class ServiceBot::Message::Msteams::ErrorNotifier
  def initialize(params:)
    @params = params
  end

  def call
    post_message
  end

  private

  def post_message
    Account.current.msteams_v2_account? ? post_v2_message : post_v1_message
  end

  def post_v1_message
    ServiceBot::Actions::V1::PostMessage.new(payload: v1_message_payload).call
  end

  def v1_message_payload
    ServiceBot::Message::PayloadFactory.new(values: @params[:message], type: :text, to: @params[:user_email], params: @params).call
  end

  def post_v2_message
    ServiceBot::Actions::PostMessage.new(payload: message_payload).call
  end

  def message_payload
    group_scope? ? payload.teams_channel_payload : payload.teams_dm_payload
  end

  def payload
    ServiceBot::Actions::MessagePayloadFactory.new(
      context: context,
      template: :simple_message_msteams,
      template_params: { message: @params[:message], weight: "Default" }
    )
  end

  def group_scope?
    @params[:group_id].present?
  end

  def context
    {
      channel_message_id: @params[:channel_message_id],
      channel_thread_id: @params[:channel_thread_id],
      group_id: @params[:group_id],
      user_email: @params[:user_email],
      channel_type: 'MS_TEAMS'
    }
  end
end
