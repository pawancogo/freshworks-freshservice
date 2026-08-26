# frozen_string_literal: true
class PurgeAssetCandidateWorker < BaseWorker
  sidekiq_options queue: :destroy_cmdb, retry: 1
  def perform(args)
    purge_asset_candidates
  end

  private

  def purge_asset_candidates
    has_error = false
    Account.current.asset_candidates.unmapped.where('created_at < ?', 30.days.ago).find_in_batches(batch_size: 300) do |candidates|
      candidate_ids = []
      candidates.each do |candidate|
        candidate.destroy!
        candidate_ids << candidate.meta['asset_mapping_id']
      rescue => e
        has_error ||= true
        log_purge_error(candidate, e)
      end
      delete_asset_mappings(candidate_ids) if candidate_ids.present?
    end
    raise "Error while deleting Asset Candidates for account:: #{Account.current.id}" if has_error
  end

  def delete_asset_mappings(candidate_ids)
    # To be moved to Kafka worker once consumers are implemented in AMS.
    Ams::ProxyService.new({}, bulk_delete_asset_mapping_endpoint(candidate_ids), :DELETE).perform
  end

  def bulk_delete_asset_mapping_endpoint(candidate_ids)
    format(Ams::Constants::CHANNEL_ENDPOINTS[:bulk_delete_asset_mappings], { ids: candidate_ids.join(',') })
  end

  def log_purge_error(candidate, err)
    NewRelic::Agent.notice_error(err, { account_id: Account.current.id, candidate_id: candidate.id })
    Rails.logger.error("Error while deleting Asset Candidate #{candidate.id} for account:: #{Account.current.id}, e:: #{err.message}")
  end
end
