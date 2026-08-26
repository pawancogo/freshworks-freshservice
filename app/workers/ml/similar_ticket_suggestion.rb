# frozen_string_literal: true
module Ml
  class SimilarTicketSuggestion < BaseWorker
    sidekiq_options queue: :ml_sts, retry: 1

    def perform(args)
      Helpdesk::MlSimilarTicketSuggestion.new(args).call
    end
  end
end
