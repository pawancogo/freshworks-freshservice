# frozen_string_literal: true

module Ams
  class DelinkIntegrations < BaseWorker
    sidekiq_options queue: :destroy_cmdb_config_items, retry: 3

    def self.enqueue(params)
      SidekiqWorker.enqueue(self, params)
    end

    def perform(args)
      IntegrationsDelinkService.call(asset_id: args[:asset_id])
    end
  end
end
