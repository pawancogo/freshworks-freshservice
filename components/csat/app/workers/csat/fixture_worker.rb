# frozen_string_literal: true

module Csat
  class FixtureWorker < BaseWorker
    include SurveyServHelper

    sidekiq_options queue: :survey_sync, retry: 1

    def perform(args)
      TransactionalFixtureService.new(params: args).call
      ScheduledFixtureService.new(params: args).call if pro_enterprise_account?
    end
  end
end
