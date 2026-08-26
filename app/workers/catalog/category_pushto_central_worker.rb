# frozen_string_literal: true

module Catalog
  class CategoryPushtoCentralWorker < BaseWorker
    sidekiq_options queue: :catalog_item_form, retry: 0, backtrace: 10
    def perform(params)
      Catalog::CategoryPushtoCentral.new(params).perform
    end
  end
end
