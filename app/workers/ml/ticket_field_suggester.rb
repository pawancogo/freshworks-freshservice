module Ml::TicketFieldSuggester
  class Predict < BaseWorker
    sidekiq_options queue: :ml_tfs, retry: 1

    def perform args
      Helpdesk::MlTicketFieldSuggester.new(args).perform_predict_api
    end
  end

  class Feedback < BaseWorker
    sidekiq_options queue: :ml_tfs

    def perform args
      if Account.current.mee_tfs_v2_erm?
        Helpdesk::MlTicketFieldSuggester.new(args).perform_feedback_api_v2
      else
        Helpdesk::MlTicketFieldSuggester.new(args).perform_feedback_api
      end
    end
  end

  class SendEligibilityEmail < BaseWorker
    sidekiq_options queue: :ml_tfs

    def perform args
      FreddyNotifier.tfs_eligibility_email(args).deliver_now
    end
  end
end