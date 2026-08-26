# frozen_string_literal: true

module MajorIncident
  class MiRestoreService < MajorIncidentFixtureService
    include Import::CustomField

    class << self
      def retrieve_retention_ticket_ids
        BaseRedis.get_key(Redis::RedisKeys.key(:major_incident_retention_ticket_ids, Account.current.id))
      end

      def enqueue_restore_worker
        return if retrieve_retention_ticket_ids.blank?
        SidekiqWorker.enqueue(Ticket::MajorIncidentRestoreWorker, {})
      end
    end

    def call
      begin
        retention_ticket_ids = self.class.retrieve_retention_ticket_ids
        restore_mi_tickets(retention_ticket_ids) if retention_ticket_ids.present?
        clear_cache_for_mi
        update_account_data_version
      rescue => e
        Rails.logger.error "Error while restore account MiRestoreService #{e.message}"
      end
    end

    private

    def restore_mi_tickets(major_incident_retention_ticket_ids)
      # Find the major incident tickets based on the retrieved IDs
      # Restore the major incident tickets by setting 'deleted' to false
      mi_ticket_ids = JSON.parse(major_incident_retention_ticket_ids)
      Helpdesk::Ticket.where(id: mi_ticket_ids).
        update_all_in_batches({ deleted: false }, nil, { exec_method_name: { send_to_esv2_and_central: [true] } })

      # Remove the Redis key since the tickets have been restored
      BaseRedis.remove_key(Redis::RedisKeys.key(:major_incident_retention_ticket_ids, Account.current.id))
    end
  end
end
