# frozen_string_literal: true

module Catalog
  class ItemsBulkDeleteWorker < BaseWorker
    sidekiq_options queue: :catalog_item_form, retry: 0, backtrace: 10
    def perform(args)
      Catalog::ItemsBulkDeleteService.new(ids: args[:ids]).hard_delete
    end
  end
end
