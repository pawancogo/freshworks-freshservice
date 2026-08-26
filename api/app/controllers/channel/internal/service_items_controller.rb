# frozen_string_literal: true

module Channel
  module Internal
    class ServiceItemsController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern

      skip_before_action :load_object
      before_action :fetch_items, only: [:fetch_catalog_items]

      ALLOWED_INCLUDES = %w[custom_fields].freeze

      def fetch_catalog_items
        view_options = { view: :channel_api_v2, root: :catalog_items }
        view_options[:includes] = parse_includes
        render_view(Catalog::ItemBlueprint, fetch_items, 200, view_options)
      end

      private

      def parse_includes
        return [] if params[:include].blank?

        requested_includes = params[:include].split(',').map(&:strip)
        requested_includes & ALLOWED_INCLUDES
      end

      def include_draft_items?
        params[:include_drafts].to_s.to_bool
      end

      def fetch_items
        if params[:ids].present?
          ids = params[:ids].split(',')
          lookup_field = (params[:lookup_by] == 'id') ? :id : :display_id
          include_draft_items? ? current_account.global_catalog_items.where(lookup_field => ids) : current_account.global_catalog_items.where(lookup_field => ids).published_items
        elsif params[:api_names].present?
          api_names = params[:api_names].split(',')
          current_account.global_catalog_items.where(api_name: api_names).published_items
        else
          []
        end
      end
    end
  end
end
