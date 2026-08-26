# frozen_string_literal: true

module Catalog
  class CategoryMovePushtoCentralWorker < BaseWorker
    sidekiq_options queue: :catalog_item_form, retry: 0, backtrace: 10
    def perform(params)
      Catalog::CategoryMovePushtoCentral.new(params).perform
    end
  end
end
