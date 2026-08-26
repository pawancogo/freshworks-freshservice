# frozen_string_literal: true
class Asset::CloudDiscovery::RelationsCleanup < BaseWorker
  sidekiq_options queue: :cloud_discovery_asset_data_processor, retry: 3

  def perform(args)
    # begin
    args.deep_symbolize_keys!
    sync_trace_id = args[:msg][:sync_trace_id]
    Rails.logger.info("trace_id=#{sync_trace_id}, account_id=#{Account.current.id}, class=relations_cleanup, method=perform, message=Cleaning up stale relations")
    Account.current.ci_relationships.where('sync_trace_id=? AND is_manual=false', sync_trace_id).each do |relation|
      relation.destroy!
    end
    # rescue => e
    #   Rails.logger.info("trace_id=#{sync_trace_id}, account_id=#{Account.current.id}, class=relations_cleanup, method=perform, message=Exception occurred, exception_message=#{e.message}. exception_backtrace=#{e.backtrace.take(15)}")
    # end
  end
end
