# frozen_string_literal: true
module PredictiveIntelligence::PiWorker
  class Feedback < BaseWorker
    include PredictiveIntelligence::Freddy
    sidekiq_options queue: :ml_tfs, retry: 1

    def perform(args)
      feedback_api(args)
    end
  end

  class SendOnboardMail < BaseWorker
    sidekiq_options queue: :ml_tfs

    def perform(args)
      FreddyNotifier.predictive_intelligence_onboard_email(args).deliver_now
    end
  end
end
