# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Conversation::ChildThread
  include ServiceBot::ExperienceHandler::Slack::Conversation::Util

  def initialize(params:)
    @params = params
  end

  def call
    add_user_mentions(description)
  end

  private

  def description
    pagination_exists? ? paginated_child_thread_messages : full_thread_description[0..3999]
  end

  def pagination_exists?
    @params[:additional_data][:has_more] && full_thread_description.to_s.size < MESSAGE_LIMIT
  end

  def paginated_child_thread_messages
    ServiceBot::ExperienceHandler::Slack::Conversation::PaginatedChildThread.new(params: @params).call
  end

  def full_thread_description
    @_full_thread_description ||= ServiceBot::ExperienceHandler::Slack::Conversation::FullThreadDescription.new(params: @params).call
  end
end
