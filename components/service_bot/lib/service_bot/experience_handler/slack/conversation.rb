# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Conversation
  include ServiceBot::ExperienceHandler::Slack::Conversation::Util

  def initialize(params:)
    @params = params
  end

  def call
    return unless @params.dig(:additional_data, :messages, 0)
    raised_from_parent_thread? ? parent_thread_description : child_thread_description
  end

  private

  def raised_from_parent_thread?
    conversation_messages.first[:ts].eql? raise_ticket_message[:ts] if conversation_messages.present?
  end

  def parent_thread_description
    ServiceBot::ExperienceHandler::Slack::Conversation::ParentThread.new(params: @params).call
  end

  def child_thread_description
    ServiceBot::ExperienceHandler::Slack::Conversation::ChildThread.new(params: @params).call
  end
end
