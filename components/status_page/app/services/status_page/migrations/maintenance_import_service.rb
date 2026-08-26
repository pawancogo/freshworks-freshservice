# frozen_string_literal: true

module StatusPage
  module Migrations
    class MaintenanceImportService < BaseService
      private

      attr_reader :maintenances_json, :maintenance_mapping_json, :agent_mapping_json, :change_mapping_json, :services_mapping_json, :maintenance_updates_json, :system_user

      def pre_migrate_setup
        @agent_mapping_json = reader.call(module_name: :agents_mapping)
        @maintenances_json = reader.call(module_name: :maintenances, default_value: {})['maintenances']
        @maintenance_updates_json = reader.call(module_name: :maintenance_updates, default_value: {})['maintenance_updates']
        @maintenance_mapping_json = get_id_mappings.presence || reader.call(module_name: :maintenances_mapping, default_value: {})
        @change_mapping_json = get_change_id_mappings.presence || reader.call(module_name: :changes_mapping, default_value: {})
        @services_mapping_json = reader.call(module_name: :service_mapping, default_value: {})
        @system_user = current_account.system_user_from_cache
        set_id_mappings_in_redis
      end

      def migrate
        if maintenances_json.blank?
          log_info('No maintenances found to migrate')
          return
        end

        log_info("Total FST maintenances count: #{maintenances_json.size}")
        start_index = imported_index
        maintenances_json[start_index..].each do |maintenance|
          maintenance_window = fetch_and_add_mapping(maintenance)
          change = nil
          ActiveRecord::Base.transaction do
            change = create_change(maintenance, maintenance_window)
            create_change_notes(maintenance, change)
          end
          add_to_change_mapping(maintenance, change)
          increment_imported_index
        end
      end

      def set_id_mappings_in_redis
        set_id_mappings(maintenance_mapping_json) if get_id_mappings.blank?
        BaseRedis.save_full_hash_in_key(change_id_mappings_redis_key, change_mapping_json) if get_change_id_mappings.blank?
      end

      def ensure_migrate_cleanup
        BaseRedis.set_expiry(id_mappings_redis_key, Constants::REDIS_EXPIRY)
        BaseRedis.set_expiry(change_id_mappings_redis_key, Constants::REDIS_EXPIRY)
      end

      def fetch_and_add_mapping(maintenance)
        if maintenance_mapping_json[maintenance['id'].to_s]
          log_info("Maintenance with ID: #{maintenance['id']} already imported")
          maintenance_window = Account.current.change_windows.maintenance_windows.find(maintenance_mapping_json[maintenance['id'].to_s])
        else
          ActiveRecord::Base.transaction do
            maintenance_window = create_maintenance_window(maintenance)
          end
          add_to_maintenance_mapping(maintenance, maintenance_window)
        end
        maintenance_window
      end

      def post_migrate_actions
        export_id_mappings
        mark_imported
      end

      def get_change_id_mappings
        BaseRedis.get_full_hash(change_id_mappings_redis_key)
      end

      def create_maintenance_window(maintenance)
        mw = Workspace.current.change_windows.maintenance_windows.new(name: "[IMPORTED]: #{sanitize(maintenance['title'])}", description: "[Imported from Freshstatus during migration]\n#{sanitize(maintenance['description'])}", start_time: maintenance['scheduled_start_time'], end_time: maintenance['scheduled_end_time'], last_updated_by: agent_mapping_json.fetch(maintenance['created_by_user'].to_s, system_user.id))
        mw.build_change_event(event_type: Itil::ChangeEvent::EVENT_TYPES[:maintenance_window], additional_info: {})
        mw.save!
        mw
      end

      def create_change(maintenance, maintenance_window)
        change = Workspace.current.itil_changes.new(
          subject: "[IMPORTED]: #{maintenance['title']}".truncate(255),
          planned_start_date: maintenance['scheduled_start_time'],
          planned_end_date: maintenance['scheduled_end_time'],
          requester_id: agent_mapping_json.fetch(maintenance['created_by_user'].to_s, system_user.id),
          change_window: maintenance_window
        )
        change.build_change_body(description: "[Imported from Freshstatus during migration]\n#{maintenance['description']}", description_html: "[Imported from Freshstatus during migration]<br/>#{maintenance['description']}")
        associate_services_to_change(maintenance, change)
        change.save!
        change.update_attribute(:status, Itil::ChangeConstants::CLOSED) if closed?(maintenance)
        change
      end

      def closed?(maintenance)
        Time.zone.now > maintenance['scheduled_end_time']
      end

      def create_change_notes(maintenance, change)
        change_notes = build_change_notes(maintenance)
        change.notes.build(change_notes) if change_notes.present?
        change.save!
      end

      def associate_services_to_change(maintenance, change)
        service_ids = maintenance['affected_components'].map { |component| JSON.parse(services_mapping_json[component['component']])['service_id'] }.join(',')
        log_info("Associating services with IDs #{service_ids}")
        change.cmdb_requests_attributes = { 'item_ids' => service_ids, 'type' => Cmdb::Request::ITEM_TYPE[:cmdb_service] }
      end

      def build_change_notes(maintenance)
        log_info('No maintenance updates data present') and return if maintenance_updates_json.blank?

        maintenance_updates = maintenance_updates_json.find { |update| update['maintenance_id'] == maintenance['id'] }
        log_info("No maintenance updates present for FST maintenance with ID #{maintenance['id']}") and return unless maintenance_updates

        maintenance_updates['updates'].map do |update|
          next if update['is_private'] == false || update['message'].blank?

          {
            user_id: agent_mapping_json[update['created_by'].to_s],
            body: update['message'],
            private: true
          }
        end.compact
      end

      def add_to_maintenance_mapping(maintenance, maintenance_window)
        log_id_mapping_info(maintenance['id'], maintenance_window.id, 'Maintenance')
        add_id_mappings(maintenance['id'], maintenance_window.id)
      end

      def add_to_change_mapping(maintenance, change)
        log_id_mapping_info(maintenance['id'], change.id, 'Change')
        BaseRedis.add_to_hash(change_id_mappings_redis_key, maintenance['id'], change.id)
      end

      def delete_change_id_mappings
        BaseRedis.remove_key(change_id_mappings_redis_key)
      end

      def export_id_mappings
        @maintenance_mapping_json = get_id_mappings
        @change_mapping_json = get_change_id_mappings
        writer.call(module_name: :maintenances_mapping, data: maintenance_mapping_json) if maintenance_mapping_json.present?
        writer.call(module_name: :changes_mapping, data: change_mapping_json) if change_mapping_json.present?
        delete_id_mappings
        delete_change_id_mappings
      end

      def module_name
        'maintenances'
      end

      def id_mappings_redis_key
        format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_MAINTENANCES_ID_MAP, account_id: current_account.id)
      end

      def change_id_mappings_redis_key
        format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_CHANGES_ID_MAP, account_id: current_account.id)
      end

      # This is done mainly for itil_change_windows table which supports utf8mb3_unicode_ci
      def sanitize(text)
        text.gsub(/[^\u0000-\uFFFF]/, '')
      end
    end
  end
end
