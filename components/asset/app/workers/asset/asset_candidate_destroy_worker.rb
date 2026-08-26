# frozen_string_literal: true
module Asset
  class AssetCandidateDestroyWorker < BaseWorker
    sidekiq_options queue: :scripts

    def perform(args)
      return unless args[:source_id] && args[:source_type]
      # Use destroy_all when we're adding callbacks to AssetCandidates model
      Account.current.asset_candidates.unmapped.where(source_id: args[:source_id], source_type: args[:source_type]).delete_all
    end
  end
end
