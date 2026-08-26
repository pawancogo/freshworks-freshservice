# frozen_string_literal: false

class ServiceBot::ExperienceHandler::Slack::Conversation::FullThreadDescription
  include ServiceBot::ExperienceHandler::Slack::Conversation::Util

  def initialize(params:)
    @params = params
  end

  def call
    full_thread_description
  end

  private

  def full_thread_description
    conversation_messages.each_with_object('') do |message, ticket_desc|
      next if raise_ticket_message[:ts].to_d > message[:ts].to_d
      ticket_desc << thread_description(message)
    end
  end
end
