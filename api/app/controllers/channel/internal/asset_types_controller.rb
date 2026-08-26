# frozen_string_literal: true

module Channel
  module Internal
    class AssetTypesController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      skip_before_action :load_object, only: [:index]

      def index
        @response_data = Asset::CiTypeBlueprint.render_as_hash(fetch_by_ids, { view: :public_api_index, root: :asset_types })
        render '/response'
      end

      def show
        @response_data = Asset::CiTypeBlueprint.render_as_hash(@item, { view: :public_api_index, root: :asset_type })
        render '/response'
      end

      private

      def validate_filter_params
        super([:ids])
      end

      def load_object
        @item = Cmdb::CiType.find_from_cache({ id: params[:id].to_i }, true)
        log_and_render_404 unless @item
      end

      def fetch_by_ids
        return [] if params[:ids].blank?
        ids = params[:ids].split(',').map(&:to_i)
        Cmdb::CiType.find_from_cache({ ids: ids }, true) || []
      end
    end
  end
end
