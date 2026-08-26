# frozen_string_literal: true
module Ams
  # worker class responsible for fetching impacted services and linking to alerts
  #
  # This worker triggers an call to Ams to perform the association of assets to alerts.
  # Usage:
  #   SidekiqWorker.enqueue(Ams::AlertAssetAssociationWorker,
  #                        { account_id: Account.current.id, alerts_assets_map: [{alert_id: 5, root_display_id:52, root_display_name: 'xyz', level: 5}]})
  class AlertAssetAssociationWorker < BaseWorker
    sidekiq_options queue: :ams_asset_sync, retry: 1

    def perform(args)
      args[:alerts_assets_map].each do |alert_asset_map|
        impacted_services(alert_asset_map.deep_symbolize_keys!)
      end
    end

    private

    # takes input of alert to root asset map and builds the alert to impacted services map
    #
    # returns an hash mapping alert to impacted services.
    def impacted_services(alert_map)
      impacted_services = find_impacted_services(alert_map)
      return unless impacted_services

      resource_asset = ::Ams::ResourceAssetService.call(resource: alert_map[:root_asset_display_name])
      if alert_map[:occurrence_time].present? && resource_asset
        link_services_and_itil_changes({
          alert_id: alert_map[:alert_id],
          impacted_assets: impacted_services,
          resource_asset_id: resource_asset.display_id,
          occurrence_time: alert_map[:occurrence_time]
        })
      else
        link_services({
          alert_id: alert_map[:alert_id],
          impacted_assets: impacted_services
        })
      end
    rescue Services::Errors::SameNamedItemsError, Services::Errors::NoItemFoundError => e
      Rails.logger.error("#{Account.current.id} - Error occurred during computation of Impacted Services for Asset- #{alert_map[:display_name]} - #{e.inspect}")
    end

    # Invokes the service to find the impacted services for the given root asset information
    def find_impacted_services(asset_map)
      ::Ams::ImpactedServicesIdentifierService.new(asset_map).call
    end

    # This functions invokes the service that makes an api request to ams to link impacted services to alerts.
    def link_services(alert_asset_association_attributes)
      ::Ams::AlertAssetAssociationService.new(alert_asset_association_attributes).call
    end

    # API call to AMS to link services and itil_changes related info
    def link_services_and_itil_changes(data)
      ::Ams::AlertAssetChangeAssociationService.new(data).call
    end
  end
end
