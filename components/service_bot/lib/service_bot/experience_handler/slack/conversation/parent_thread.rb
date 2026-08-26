# frozen_string_literal: false

class ServiceBot::ExperienceHandler::Slack::Conversation::ParentThread
  include ServiceBot::ExperienceHandler::Slack::Conversation::Util

  def initialize(params:)
    @params = params
  end

  def call
    add_user_mentions(parent_thread_description)
  end

  private

  def parent_thread_description
    conversation_messages.each_with_object('') do |message, ticket_desc|
      ticket_desc << thread_description(message)
      return ticket_desc[0..(MESSAGE_LIMIT - 1)] if ticket_desc.size > MESSAGE_LIMIT
    end
  end
end
