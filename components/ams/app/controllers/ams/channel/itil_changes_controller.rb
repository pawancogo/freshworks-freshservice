# frozen_string_literal: true

module Ams
  module Channel
    class ItilChangesController < Ams::ChannelController
      include Ams::ChannelConcern
      include Ams::ItilChangesConcern

      before_action :parse_ids_in_params, :validate_open_changes_params, only: [:open_changes]

      # GET /api/channel/alert-management/changes?include=window&asset_ids=#{asset_ids}
      def index
        render_view(Change::ChangeBlueprint, alert_suppressed_itil_changes, :ok, blueprinter_options)
      end

      # GET /api/channel/alert-management/changes/open-changes?alert_occurrence_time=2025-09-09T08:33:17Z&asset_ids=1,2,3
      def open_changes
        render_view(Change::ChangeBlueprint, get_alert_suppressed_changes, :ok, { root: :associated_changes, view: :changes_with_alert_suppressed_mws })
      end

      private

      def blueprinter_options
        { root: :itil_changes, view: :changes_with_alert_suppressed_mws }
      end

      def alert_suppressed_itil_changes
        ::Ams::AlertSuppressedItilChangesService.new({
          asset_ids: params[:asset_ids].split(','),
          alert_occurrence_time: params[:alert_occurrence_time]
        }).call
      end

      def validate_filter_params
        super(%w(asset_ids include alert_occurrence_time))
      end

      def get_alert_suppressed_changes
        ::Ams::ItilOpenChangesService.new(alert_occurrence_time: params[:alert_occurrence_time], businessapp_ids: params[:businessapp_ids], asset_ids: params[:asset_ids], resource_ids: params[:resource_ids], device_ids: params[:device_ids]).call
      end
    end
  end
end
