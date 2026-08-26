# frozen_string_literal: true

class Channel::CatalogItemsController < ChannelController
  around_replica_for(actions: %i[index])
  before_action :fetch_items, only: [:fetch_catalog_items]
  skip_before_action :load_object, only: [:fetch_catalog_items]

  def show
    head(404) && return unless @item
    render_view(Catalog::ItemBlueprint, @item, 200, view: :channel_api, root: :catalog_item)
  end

  def index
    load_category
    # category_id is expected as request param. Items will be filterd in index based on category_id param
    head(404) && return unless @category
    load_objects(fetch_items_from_category)
    render_view(Catalog::ItemBlueprint, @items, 200, {view: :channel_api, root: :catalog_items})
  end

  def fetch_catalog_items
    render_view(Catalog::ItemBlueprint, fetch_items, 200, {view: :private_channel, root: :catalog_items})
  end

  private

  def fetch_items
    ids = params[:ids].split(',')
    ids.present? ? current_account.global_catalog_items.where(display_id: ids)
                  .includes([:agent_group_visibilities, :agent_workspace_visibilities, :group_visibilities, :requester_group_visibilities])
                  .published_items : []
  end

  def scoper
    current_account.catalog_items.active.visible
  end

  def load_category
    @category = current_account.catalog_categories.visible.find_by(id: params[:category_id]) if params[:category_id]
  end

  def fetch_items_from_category
    @category.catalog_items.active.visible
  end

  def load_object
    @item = scoper.find_by(display_id: params[:id])
  end

  def validate_filter_params
    super([:category_id])
  end
end
