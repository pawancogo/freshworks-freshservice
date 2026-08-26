# frozen_string_literal: true

class PodShardMappingUpdate < BaseWorker
  sidekiq_options queue: :pod_shard_mapping_update, retry: 3, backtrace: true, failures: :exhausted

  def perform(args)
    Fdadmin::ApiCalls.connect_main_pod(args)
  end

  def self.sidekiq_retries_exhausted(msg, exp)
    notify_on_retries_exhausted('PodShardMappingUpdate retries exhausted', msg['args'].inspect)
  end
end
