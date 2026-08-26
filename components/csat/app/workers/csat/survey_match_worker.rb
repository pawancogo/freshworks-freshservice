# frozen_string_literal: true

module Csat
  class SurveyMatchWorker < BaseWorker
    sidekiq_options queue: :survey_sync, retry: 1

    def perform(args)
      set_current_user(args)
      SurveyMatcher.call(action: :fetch_matched_survey , params: args)
    end
  end
end
