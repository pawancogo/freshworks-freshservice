# frozen_string_literal: true
class RefreshPopularItems < BaseWorker
  sidekiq_options queue: :catalog_item_form, retry: 1

  def perform(args)
    Catalog::PopularItems.new.refresh_cache
  end
end
