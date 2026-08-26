# frozen_string_literal: true
module Aurora
  class OffboardAuroraService < BaseWorker
    class AuroraOffboardError < StandardError; end
    sidekiq_options queue: :es_alias_queue

    def perform(args)
      begin
        AuroraSearchService::Client.new(account_id: args[:account_id]).offboard_account
      rescue => e
        Rails.logger.info("Error while offboarding account from aurora service - #{args[:account_id]} - #{e.message}")
        Sherlock::Agent.notice_error(e)
        raise AuroraOffboardError, "Aurora Offboarding failed for Account Id: #{args[:account_id]}"
      end
    end
  end
end
