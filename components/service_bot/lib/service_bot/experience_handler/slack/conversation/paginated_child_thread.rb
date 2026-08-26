# frozen_string_literal: false

class ServiceBot::ExperienceHandler::Slack::Conversation::PaginatedChildThread
  include ServiceBot::ExperienceHandler::Slack::Conversation::Util

  def initialize(params:)
    @params = params
  end

  def call
    child_messages
  end

  private

  def child_messages
    conversation_replies[:messages].each_with_object('') do |message, ticket_desc|
      ticket_desc << child_description(message)
      return ticket_desc[0..(MESSAGE_LIMIT - 1)] if ticket_desc.size > MESSAGE_LIMIT
    end
  end

  def conversation_replies
    @_conversation_replies ||= ServiceBot::Actions::SlackConversation.new(params: @params).call
  end

  def child_description(message)
    "<b>#{reply_user_name(message)}</b>: #{conversation_message(message)}"
  end

  def reply_user_name(message)
    child_users[message[:user]] || message[:user]
  end

  def child_users
    reply_users(conversation_replies)
  end
end
