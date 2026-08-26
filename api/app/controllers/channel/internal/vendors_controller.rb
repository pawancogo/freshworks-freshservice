# frozen_string_literal: true

module Channel
  module Internal
    class VendorsController < ::Cmdb::ApiVendorsController
      include Channel::Internal::InternalServicesConcern
      before_action :require_feature

      private

      def require_feature
        render_request_error(:require_feature, 403) if !Account.current.features_included?(:journeys)
      end

      def validate_filter_params
        render_error_and_return(:blank_vendor_ids, :bad_request) if params[:ids].blank?
      end

      def load_objects
        @items = scoper.where(id: params[:ids].split(',')).includes(:address).order(order_clause)
      end
    end
  end
end
