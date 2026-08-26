# frozen_string_literal: true

module StatusPage
  module Migrations
    class TicketsImportService < BaseService
      include Helpdesk::TagMethods

      private

      attr_reader :incidents, :incident_updates, :services_mapping, :incident_ticket_mapping, :system_user

      def pre_migrate_setup
        @incidents = reader.call(module_name: :incidents, default_value: {})['incidents']
        @incident_updates = reader.call(module_name: :incident_updates, default_value: {})['incident_updates']
        @services_mapping = reader.call(module_name: :service_mapping, default_value: {})
        @incident_ticket_mapping = get_id_mappings.presence || reader.call(module_name: :incident_ticket_mapping, default_value: {})
        @system_user = current_account.system_user_from_cache
        set_id_mappings_in_redis
      end

      def migrate
        if incidents.blank?
          log_info('No incidents found to migrate')
          return
        end

        log_info("Total incidents count: #{incidents.size}")
        start_index = imported_index
        incidents[start_index..].each do |incident|
          process_ticket(incident)
          increment_imported_index
        end
      end

      def set_id_mappings_in_redis
        set_id_mappings(incident_ticket_mapping) if get_id_mappings.blank?
      end

      def post_migrate_actions
        @incident_ticket_mapping = get_id_mappings
        writer.call(module_name: :incident_ticket_mapping, data: incident_ticket_mapping) if incident_ticket_mapping.present?
        delete_id_mappings
        mark_imported
      end

      def process_ticket(incident)
        return if already_imported?(incident['id'])

        params = payload(incident)
        ActiveRecord::Base.transaction do
          ticket = Workspace.current.tickets.create!(params)
          notes = get_transformed_updates(incident['id'])
          ticket.notes.build(notes) if notes.present?
          create_tags(['Imported from Freshstatus'], ticket)
          ticket.save!
          add_to_incident_ticket_mapping(incident['id'].to_s, ticket)
        end
      end

      def already_imported?(incident_id)
        log_info("Incident with ID: #{incident_id} already imported") and true if incident_ticket_mapping[incident_id.to_s].present?
      end

      def payload(incident)
        cmdb_item_ids = incident['affected_components'].map { |service| JSON.parse(services_mapping[service['component']])['service_id'] }.compact
        {
          subject: "[IMPORTED]: #{incident['title']}".truncate(255),
          ticket_body_attributes: { description: "[Imported from Freshstatus during migration]\n#{incident['description']}", description_html: "[Imported from Freshstatus during migration]<br/>#{incident['description']}" },
          requester_id: system_user.id,
          status: incident_status(incident),
          ticket_type: TicketConstants::INCIDENT,
          cmdb_requests_attributes: { 'item_ids' => cmdb_item_ids, 'cmdb_request_type' => 'service' }
        }
      end

      def incident_status(incident)
        incident['end_time'].present? ? ::Ticket::TicketField::TicketStatus::CLOSED : ::Ticket::TicketField::TicketStatus::OPEN
      end

      def get_transformed_updates(incident_id)
        log_info('No incident updates data present') and return if incident_updates.blank?

        incident = incident_updates.find { |inc| inc['incident_id'] == incident_id }
        if incident.present?
          transform_updates(incident['updates'])
        else
          log_info("No updates found for incident: #{incident_id}")
          nil
        end
      end

      def transform_updates(updates)
        updates.map do |update|
          next if update['is_private'] == false || update['message'].empty?
          {
            user_id: system_user.id,
            note_body_attributes: { body: update['message'], body_html: update['message'] },
            private: true
          }
        end.compact
      end

      def add_to_incident_ticket_mapping(incident_id, ticket)
        log_id_mapping_info(incident_id, ticket.id, module_name)
        add_id_mappings(incident_id, {
          id: ticket.id,
          display_id: ticket.display_id
        }.to_json)
      end

      def module_name
        'tickets'
      end

      def id_mappings_redis_key
        format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_TICKETS_ID_MAP, account_id: current_account.id)
      end
    end
  end
end
