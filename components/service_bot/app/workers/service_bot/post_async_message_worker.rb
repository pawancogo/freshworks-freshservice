# frozen_string_literal: true

class ServiceBot::PostAsyncMessageWorker < BaseWorker
  sidekiq_options queue: :freshchannel_message, retry: 1
  ACTION_HANLDER = {
    ask_feedback: ServiceBot::Requests::ActionHandler::AskFeedback
  }.with_indifferent_access

  def perform(args)
    args = args.with_indifferent_access
    Account.current.users.find(args[:current_user_id]).make_current
    ACTION_HANLDER[args[:action]].new(params: args[:params]).call
  end
end
