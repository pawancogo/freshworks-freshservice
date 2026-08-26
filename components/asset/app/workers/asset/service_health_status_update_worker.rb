# frozen_string_literal: true

module Asset
  class ServiceHealthStatusUpdateWorker < BaseWorker
    sidekiq_options queue: :asset_health_status

    def self.enqueue(args)
      SidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      if item_id = args[:item_id]
        call(item_id, args[:event_info])
      elsif args[:item_ids]
        args[:item_ids].each do |item_id|
          call(item_id, args[:event_info])
        end
      end
    end

    private

    def call(item_id, event_info)
      ServiceHealthStatusUpdater.new(item_id, event_info).call
    end
  end
end
