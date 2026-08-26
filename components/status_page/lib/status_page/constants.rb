# frozen_string_literal: true

module StatusPage
  module Constants
    extend self

    ACCOUNT_STATUS = {
      suspended: 0,
      active: 1,
      trial: 2
    }.freeze

    MODULE_TYPES = {
      'Helpdesk::Ticket': 1,
      'Itil::ChangeWindow': 2
    }.freeze

    CHANNEL_URI = '/api/channel/status'

    ENDPOINTS = {
      status_page: "#{CHANNEL_URI}/pages",
      account: "#{CHANNEL_URI}/accounts",
      erm_sync: "#{CHANNEL_URI}/accounts/%{account_id}/erm-sync",
      erm_migrate: "#{CHANNEL_URI}/accounts/%{account_id}/erm-migrate",
      incidents: {
        member: "#{CHANNEL_URI}/incidents/%{id}", # Shared URI pattern for show, update, and delete
        collection: "#{CHANNEL_URI}/incidents/"
      },
      incident_updates: {
        collection: "#{CHANNEL_URI}/incidents/%{incident_id}/updates",
        member: "#{CHANNEL_URI}/incidents/%{incident_id}/updates/%{id}"
      },
      maintenances: {
        member: "#{CHANNEL_URI}/maintenances/%{id}", # Shared URI pattern for show, update, and delete
        collection: "#{CHANNEL_URI}/maintenances/"
      },
      maintenance_updates: {
        collection: "#{CHANNEL_URI}/maintenances/%{maintenance_id}/updates",
        member: "#{CHANNEL_URI}/maintenances/%{maintenance_id}/updates/%{id}"
      },
      incident_templates: {
        member: "#{CHANNEL_URI}/incidents/templates/%{id}/preview"
      },
      maintenance_templates: {
        member: "#{CHANNEL_URI}/maintenances/templates/%{id}/preview"
      },
      service_intersection: {
        collection: "#{::StatusPage::Constants::CHANNEL_URI}/service-components/intersect"
      },
      itam_services_intersection: {
        collection: "#{::StatusPage::Constants::CHANNEL_URI}/service-components/intersection"
      },
      account_incidents: {
        collection: "#{CHANNEL_URI}/account/incidents"
      },
      account_maintenances: {
        collection: "#{CHANNEL_URI}/account/maintenances"
      }
    }.freeze
  end
end
