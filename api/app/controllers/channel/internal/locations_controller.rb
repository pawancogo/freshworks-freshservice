# frozen_string_literal: true

module Channel
  module Internal
    class LocationsController < ::Cmdb::ApiLocationsController
      include Channel::Internal::InternalServicesConcern

      private

      def validate_filter_params
        return if params[:ids].blank?
      end

      def index_scoper
        if params[:ids].present?
          scoper.where(id: params[:ids].split(',')).includes(:address).order(order_clause)
        else
          scoper.includes(:address).order(order_clause)
        end
      end
    end
  end
end
