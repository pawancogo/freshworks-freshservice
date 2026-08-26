# frozen_string_literal: true

module Catalog
  class ItemsBulkUpdateWorker < BaseWorker
    sidekiq_options queue: :catalog_item_form, retry: 1
    def perform(args)
      Account.current.catalog_items.where(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]).find_in_batches(batch_size: 500) do |item|
        Catalog::ItemsBulkUpdateService.new(params: args[:params].deep_symbolize_keys, items: item).perform
      end
    end
  end
end
