# frozen_string_literal: true

module Catalog
  class RteDowngradeWorker < BaseWorker
    sidekiq_options queue: :catalog_item_form, retry: 1

    def perform(args = {})
      ServiceCatalog::ServiceObjects::RteDowngradeService.new.call
    end
  end
end
