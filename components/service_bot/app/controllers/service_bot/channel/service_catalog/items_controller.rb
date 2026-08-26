# frozen_string_literal: true

module ServiceBot
  module Channel
    module ServiceCatalog
      class ItemsController < ServiceBot::ApplicationController
        skip_before_action :check_privilege, :verify_authenticity_token, :load_object, raise: false
        SHOW_VIEWS = %w(multiturn)
        def show
          if item
            render_data(item_json)
          else
            render_request_error(:item_not_found, :not_found)
          end
        end

        private

        def feature_name
          FeatureConstants::SERVICE_CATALOG
        end

        def item
          @item ||= scoper.visible_to_user(current_user).find_by(id: params[:id])
        end

        def item_json
          Catalog::ItemBlueprint.render_as_hash(item, view: view, mandatory_fields: params[:mandatory_fields], root: :service_item, params: params)
        end

        def scoper
          current_account.catalog_items.active.visible
        end

        def view
          params[:feature].in?(SHOW_VIEWS) ? params[:feature].to_sym : :public_api
        end
      end
    end
  end
end
