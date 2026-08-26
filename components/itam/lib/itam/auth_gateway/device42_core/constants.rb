# frozen_string_literal: true
module Itam
  module AuthGateway
    module Device42Core
      module Constants
        extend self

        CHANNEL_URI = '/api/channel/itam'.freeze
        LANDING_URI = '/itam/core'.freeze

        ENDPOINTS = {
          config_items: "#{self::CHANNEL_URI}/config-items",
          impacted_services: "#{self::CHANNEL_URI}/impacted-services",
          vendors: "#{self::CHANNEL_URI}/vendors",
          part_models: "#{self::CHANNEL_URI}/partmodels",
          hardware_models: "#{self::CHANNEL_URI}/hardwares",
          software_components: "#{self::CHANNEL_URI}/software",
          devices: "#{self::CHANNEL_URI}/devices",
          resources: "#{CHANNEL_URI}/resources",
          assets: "#{CHANNEL_URI}/assets",
          business_services: "#{CHANNEL_URI}/businessservices/",
          fields: "#{CHANNEL_URI}/ws/%{ws_id}/fields-config/",
          asset_types: "#{CHANNEL_URI}/assets/types",
          physical_subtypes: "#{CHANNEL_URI}/physical-subtypes",
          software_details: "#{self::CHANNEL_URI}/software_details",
          application_groups: "#{CHANNEL_URI}/appgroups",
          application_components: "#{CHANNEL_URI}/appcomps",
          parts: "#{self::CHANNEL_URI}/parts",
          buildings_check: "#{CHANNEL_URI}/buildings/check",
          mru_details: "#{CHANNEL_URI}/get_mru_details",
          onboard_tenant: "#{CHANNEL_URI}/onboard_tenant/"
        }.freeze

        LANDING_PAGE_ENDPOINTS = {
          asset: "#{LANDING_URI}/asset",
          device: "#{LANDING_URI}/device",
          resource: "#{LANDING_URI}/resource",
          business_service: "#{LANDING_URI}/businessservice",
          application_group: "#{LANDING_URI}/applicationgroup",
          application_component: "#{LANDING_URI}/appcomp"
        }.with_indifferent_access.freeze

        CONTENT_TYPES = {
          form: 'application/x-www-form-urlencoded',
          json: 'application/json'
        }
      end
    end
  end
end
