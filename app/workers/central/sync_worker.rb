# frozen_string_literal: true
module Central
  class SyncWorker < BaseWorker
    sidekiq_options queue: :central_sync, retry: 1

    def perform(args)
      # When the job is rescheduled for delayed processing, we get original job_id in args
      job_id = args[:job_id] || jid
      Rails.logger.info "Processing Central sync for job_id: [#{job_id}], account: [#{args[:account_id]}], model: [#{args[:model]}]"
      args[:job_id] = job_id
      Sharding.run_on_replica do
        begin
          "Central::Sync::Models::#{args[:model].classify}".constantize.new(args).sync
          Rails.logger.info "Processed Central sync for job_id: [#{job_id}], account: [#{args[:account_id]}], model: [#{args[:model]}]"
        rescue => e
          NewRelic::Agent.notice_error(e, {account_id: Account.current.id, message: "Exception in central re-sync for job: [#{job_id}]"})
          Central::SyncStatus.fetch(job_id)&.error
        end
      end
    end
  end
end
