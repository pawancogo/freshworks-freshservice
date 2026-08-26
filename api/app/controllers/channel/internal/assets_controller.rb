# frozen_string_literal: true

module Channel
  module Internal
    class AssetsController < ::Asset::AssetsController
      include Channel::Internal::InternalServicesConcern
      skip_before_action :load_object, only: [:fetch_services]
      before_action :validate_fetch_params, only: [:fetch_services]

      def fetch_services
        ids = params[:ids].split(',').map(&:strip)
        @services = (params[:field_name] == 'display_id') ? scoper.where(display_id: ids) : scoper.where(id: ids)
        render_view(Asset::ConfigItemBlueprint, @services, :ok, {view: :channel_api_workflow_service, root: :services})
      end

      private

      def load_object
        @item = scoper.find_by(id: params[:id])
        log_and_render_404 and return unless @item
      end

      def validate_filter_params
        render_error_and_return(:blank_display_id, :bad_request) if params[:display_id].blank?
      end

      def active_assets_condition(wkp_condition)
        active_assets_clause = ActiveRecord::Base.sanitize_sql_array(['cmdb_config_items.deleted = 0 AND cmdb_config_items.disabled = 0 AND cmdb_config_items.id IN (?)', params[:display_id].split(',')])
        wkp_condition.present? ? "#{active_assets_clause} #{wkp_condition}" : active_assets_clause
      end
    end
  end
end
