# frozen_string_literal: true
# worker to bulk update all the field of config items.
class Asset::AssetBulkUpdateWorker < BaseWorker
  sidekiq_options queue: :random_jobs

  def perform(args)
    return unless args[:condition] && args[:attributes]
    Cmdb::ConfigItem.joins(args[:joins]).where(args[:condition]).distinct.find_in_batches(batch_size:300) do |config_items|
      config_items.each do |config_item|
        config_item.attributes = args[:attributes]
        config_item.save!(validate: false)
      end
    end
  end
end
