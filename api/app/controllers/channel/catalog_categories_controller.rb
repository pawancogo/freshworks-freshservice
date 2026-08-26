# frozen_string_literal: true

class Channel::CatalogCategoriesController < ChannelController
  include ReadsToSlave

  def index
    super
    render_view(Catalog::CategoryBlueprint, @items, 200, {view: :channel_api, root: :catalog_categories})
  end

  def show
    render_view(Catalog::CategoryBlueprint, @item, 200, {view: :channel_api, root: :catalog_category})
  end

  private

  def scoper
    current_account.catalog_categories.visible
  end
end
