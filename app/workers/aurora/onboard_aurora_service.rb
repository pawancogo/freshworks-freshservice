# frozen_string_literal: true
module Aurora
  class OnboardAuroraService < BaseWorker
    class AuroraOnboardError < StandardError; end # custom error for onbaording failures

    sidekiq_options queue: :es_alias_queue

    def perform(args)
      account_id = Account.current.id
      base_language = Account.current.language.to_s
      begin
        AuroraSearchService::Client.new(account_id: account_id, base_language: base_language).onboard_account
      rescue => e
        Rails.logger.info("Error while onboarding account to aurora service - #{account_id} - #{e.message}")
        Sherlock::Agent.notice_error(e)
        raise AuroraOnboardError, "Aurora Onboarding failed for Account Id: #{account_id}"
      end
    end
  end
end
