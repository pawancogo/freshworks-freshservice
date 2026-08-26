# frozen_string_literal: true

module StatusPage
  module Migrations
    class AgentsImportService < BaseService
      private

      attr_reader :role_id, :id_mapping, :agents_data

      # Primary methods
      def pre_migrate_setup
        EmailNotification.enable!(current_account)
        @role_id = current_account.roles.find_by(name: 'IT Ops Agent').id
        @id_mapping = get_id_mappings.presence || reader.call(module_name: :agents_mapping, default_value: {})
        @agents_data = fetch_and_validate_data
        set_id_mappings_in_redis
      end

      def migrate
        return if agents_data.blank?

        start_index = imported_index
        agents_data[start_index..].each do |agent_info|
          process_agent_data(agent_info)
          increment_imported_index
        end
      end

      def set_id_mappings_in_redis
        set_id_mappings(id_mapping) if get_id_mappings.blank?
      end

      def ensure_migrate_cleanup
        EmailNotification.disable_notification(current_account)
      end

      def export_id_mappings
        @id_mapping = get_id_mappings
        writer.call(module_name: :agents_mapping, data: id_mapping) if id_mapping.present?
        delete_id_mappings
      end

      # Helper methods
      def fetch_and_validate_data
        data_json = reader.call(module_name: :agents, default_value: {})
        if data_json.blank? || data_json['agents'].blank?
          log_info("No data found for account ID: #{current_account.id}")
          return
        end
        log_info("Total agents to import: #{data_json['agents'].size}")
        data_json['agents']
      end

      def process_agent_data(agent_info)
        agent_name, agent_email, agent_id = [agent_info['user_details']['full_name'], agent_info['user_details']['email'], agent_info['user_details']['id']]
        return if already_imported?(agent_id)

        if agent_email.blank?
          log_error("Agent with user ID: #{agent_id} has no email")
          return
        end

        if existing_users_mapping[agent_email].present?
          collect_id_mapping(agent_id, existing_users_mapping[agent_email])
          log_info("Agent with email: #{agent_email} already exists")
          return
        end

        agent = nil
        ActiveRecord::Base.transaction do
          agent = AgentCreator.call(name: agent_name, email: agent_email, role: agent_info['role'], role_id: role_id)
        end
        collect_id_mapping(agent_id, agent.user_id)
      end

      def already_imported?(agent_id)
        return if id_mapping[agent_id.to_s].blank?

        log_info("Agent with ID: #{agent_id} already imported")
        true
      end

      def collect_id_mapping(fst_agent_id, user_id)
        log_id_mapping_info(fst_agent_id, user_id, module_name)
        add_id_mappings(fst_agent_id, user_id)
      end

      def existing_users_mapping
        @existing_user_emails ||= current_account.users.where(email: agents_data.map { |data| data['user_details']['email'] }).pluck(:email, :id).to_h
      end

      def post_migrate_actions
        export_id_mappings
        mark_imported
      end

      def module_name
        'agents'
      end

      def id_mappings_redis_key
        format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_AGENTS_ID_MAP, account_id: current_account.id)
      end
    end
  end
end
