# frozen_string_literal: true
class ServiceBot::ChannelMessage
  attr_accessor :account_id, :channel_id, :user_id, :email, :request_id, :channel_type
  attr_accessor :query, :message_type, :event, :received_at, :data
  attr_accessor :reply, :reply_type
  attr_accessor :template, :data, :blueprint_view, :query_info, :cards, :title, :translations, :reply_to_id, :version

  def initialize(message_params)
    @account_id = account_id(message_params)
    @channel_id = message_params.dig(:client, :channelId) || message_params.dig(:client, :channel_id) || message_params.dig(:channel_context, :channel_id)
    @user_id = User.current.try(:id)
    @email = email_id(message_params)
    @request_id = message_params[:requestId] || message_params[:request_id]
    @channel_type = message_params[:channelType] || message_params.dig(:channel_context, :channel_type) || message_params[:channel_type]
    @event = message_params[:event]
    @received_at = message_params[:receivedAt] || message_params[:received_at]
    @query = message_params.dig(:message, :content, :text)
    @data = message_params.dig(:message, :content, :payLoad)
    @message_type = message_params.dig(:message, :content, :type)
  end

  def add_response_data(response)
    response.enrich_message(self)
  end

  private

  def email_id(message_params)
    message_params.dig(:appUser, :profile, :profileUniqueId) || message_params.dig(:app_users, 0, :profile, :profile_unique_id) || message_params.dig(:channel_context, :user_email)
  end

  def account_id(message_params)
    message_params.dig(:client, :accountId) || message_params.dig(:client, :account_id) ||
      message_params.dig(:channel_context, :account_id) || Account.current&.id
  end
end
