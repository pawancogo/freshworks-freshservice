# frozen_string_literal: true
module Ticket
  module Search
    module Constants
      TICKET_MODULES = [
        { class_name: 'Cmdb::Application', write_name: 'SOFTWARE' },
        { class_name: 'Helpdesk::TicketStatus', write_name: 'TICKET_STATUS' },
        { class_name: 'Helpdesk::TicketField', write_name: 'TICKET_FIELD' },
        { class_name: 'Helpdesk::TicketSource', write_name: 'TICKET_SOURCE' },
        { class_name: 'Catalog::Item', write_name: 'SERVICE_ITEM' }
      ].deep_freeze

      TICKET_USER_WRITE = [
        { module: :tickets, attribute: :requester },
        { module: :tickets, attribute: :created_by_user, joins: {schema_less_ticket: :created_by_details} },
        { module: :tickets, attribute: :ticket_user_lookup, joins: :ticket_additional_data, use_index: :primary, split_class: 'Helpdesk::TicketAdditionalData', object_id_column: :ticket_id, split_joins: :ticket }
      ].deep_freeze

      TICKET_FIELD_WRITE = [
        { module: :tickets }
      ].deep_freeze

      TICKET_SOURCE_WRITE = [
        { module: :tickets, attribute: :ticket_source }
      ].deep_freeze

      TICKET_LOCATION_WRITE = [
        { module: :tickets, attribute: :ticket_location_lookup, joins: :ticket_additional_data, use_index: :primary, split_class: 'Helpdesk::TicketAdditionalData', object_id_column: :ticket_id, split_joins: :ticket }
      ].deep_freeze

      TICKET_DEPARTMENT_WRITE = [
        { module: :tickets, attribute: :department },
        { module: :tickets, attribute: :ticket_department_lookup, joins: :ticket_additional_data, use_index: :primary, split_class: 'Helpdesk::TicketAdditionalData', object_id_column: :ticket_id, split_joins: :ticket }
      ].deep_freeze

      TICKET_GROUP_WRITE = [
        { module: :tickets, attribute: :group }
      ].deep_freeze

      TICKET_STATUS_WRITE = [
        { module: :tickets, attribute: :ticket_status }
      ].deep_freeze

      SOFTWARE_WRITE = [
        { module: :tickets, attribute: :software, joins: :cmdb_requests }
      ].deep_freeze

      SERVICE_ITEM_WRITE = [
        { module: :tickets, attribute: :service_item, joins: :requested_catalog_items }
      ].deep_freeze

      TICKET_ASSET_WRITE = [
        { module: :tickets, attribute: :asset },
        { module: :tickets, attribute: :service_impact },
        { module: :tickets, attribute: :ticket_asset_lookup, joins: :ticket_additional_data, use_index: :primary, split_class: 'Helpdesk::TicketAdditionalData', object_id_column: :ticket_id, split_joins: :ticket }
      ].deep_freeze

      TICKET_WORKSPACE_WRITE = [
        { module: :tickets, attribute: :workspace }
      ].deep_freeze
    end
  end
end
