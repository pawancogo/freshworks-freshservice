# frozen_string_literal: true

module Ams
  module Channel
    class AlertAssetMappingsController < Ams::ChannelController
      before_action :validate_associate_assets_params, only: :associate_impacted_services

      # action for path 'alerts/link-impacted-services'
      #
      # Triggers the process of linking impacted services to alerts
      #
      # params:
      #   params will be of following format:
      #   @example
      #      {
      #        alert_assets_map: [
      #           {
      #              alert_id: 5,
      #              root_display_id: 55,
      #              root_display_name: 'xyz',
      #              level: 3
      #            }
      #         ]
      #      }
      def associate_impacted_services
        SidekiqWorker.enqueue(Ams::AlertAssetAssociationWorker, { account_id: current_account.id, alerts_assets_map: params[:alerts_assets_map]})
        head :accepted
      end

      private

      # performs validation of params based on the action and returns bad request response if necessary.
      def validate_associate_assets_params
        validator = Ams::AlertAssociateImpactedServicesValidation.new(params)
        render_errors(validator.errors, validator.error_options.merge({code: 400})) unless validator.valid?
      end

      def feature_name
        Asset::ServiceConstants.services_features
      end
    end
  end
end
