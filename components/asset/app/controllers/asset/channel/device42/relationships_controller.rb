# frozen_string_literal: true
module Asset
  module Channel
    module Device42
      class RelationshipsController < Asset::RelationshipsController
        include CommonConcern

        private

        def load_module_object
          @module_obj = current_account.config_items.find_by(display_id: params[:id])
          log_and_render_404(params[:id]) and return unless @module_obj
        end

        def per_page
          return super unless action_name == 'index' # Override per_page to limit to 1000 for Device42 channel API index action
          params[:per_page]&.to_i || Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_PAGE
        end

        def load_objects
          if index?
            items = scoper.use_index(Asset::RelationshipConstants::CI_RELATIONSHIPS_INDEX_ACCOUNT_DELETED_ID)
              .includes(:primary, :secondary)
              .order(order_clause)
            @items = paginate_items(items)
          else
            super
          end
        end
      end
    end
  end
end
