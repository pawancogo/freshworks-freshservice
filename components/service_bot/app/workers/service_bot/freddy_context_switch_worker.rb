# frozen_string_literal: true

module ServiceBot
  class FreddyContextSwitchWorker < BaseWorker
    sidekiq_options queue: :freddy_feedback

    def perform(args)
      IntegrationServices::Services::Freddy::ContextSwitch.new(params: args[:params]).call
    end
  end
end
