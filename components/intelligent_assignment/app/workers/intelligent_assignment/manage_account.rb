# frozen_string_literal: true
module IntelligentAssignment
  class ManageAccount < BaseWorker
    sidekiq_options queue: :route_iq, retry: 3

    def perform(args)
      IntelligentAssignment::RouteIq::AccountService.call(operation: args[:operation], payload: args[:payload], options: args[:options])
    end
  end
end
