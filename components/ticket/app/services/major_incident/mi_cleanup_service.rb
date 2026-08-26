# frozen_string_literal: true

module MajorIncident
  class MiCleanupService < MajorIncidentFixtureService
    include Import::CustomField
    include Redis::OthersRedis

    def call
      # Ensuring feature is not available in account at the time of cleanup
      return if current_account.features.major_incident?
      delete_mi_section_and_fields
      hard_delete_mi_tickets_from_account
      clear_cache_for_mi
      update_account_data_version
    end

    private

    def delete_mi_section_and_fields
      mi_section = account_mi_section
      Rails.logger.info("Processing delete_mi_section_and_fields #{mi_section}")
      return unless mi_section

      mi_section.section_fields.find_each(batch_size: MajorIncidentFixtureService::BATCH_SIZE) do |section_field|
        section_field.base_field.destroy
      end
      mi_section.destroy!
    end

    # Post retention hard delete all the MI tickets in account.
    def hard_delete_mi_tickets_from_account
      Rails.logger.info('Processing hard_delete_mi_tickets_from_account')
      current_account.tickets.major_incidents.find_each(batch_size: MajorIncidentFixtureService::BATCH_SIZE, &:destroy!)

      # Remove the Redis key since the tickets has been hard deleted
      redis_key = Redis::RedisKeys.key(:major_incident_retention_ticket_ids, current_account.id)
      BaseRedis.remove_key(redis_key)
    end
  end
end
