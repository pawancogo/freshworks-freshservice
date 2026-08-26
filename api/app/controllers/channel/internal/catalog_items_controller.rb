# frozen_string_literal: true

module Channel
  module Internal
    class CatalogItemsController < ::Channel::CatalogItemsController
      def show
        head(:not_found) && return unless @item
        render_view(Catalog::ItemBlueprint, @item, 200, view: :channel_api_fields, root: :catalog_item)
      end

      def load_object
        if params[:lookup_by] == 'display_id'
          @item = scoper.find_by(display_id: params[:id])
        else
          @item = scoper.find_by(id: params[:id])
        end
      end
    end
  end
end
