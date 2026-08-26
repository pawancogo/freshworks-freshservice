# frozen_string_literal: true

module Karafka
  module SkillCore
    class AgentCentralPushService < SyncService
      SKILL_CHANGE_KEYS = %w[skills_added skills_removed skills_enabled skills_disabled].freeze

      def call
        return false unless valid_payload?

        agent = find_agent(user_id)
        return false unless agent

        process_skill_changes(agent)
      rescue => e
        Rails.logger.error("AgentCentralPushService failed: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
      end

      private

      def payload_value(*keys)
        payload.dig(*keys)
      end

      def user_id
        @user_id ||= payload_value('model_properties', 'user_id')
      end

      def actor_id
        @actor_id ||= payload_value('actor', 'id')
      end

      def actor_type
        @actor_type ||= payload_value('actor', 'type')
      end

      def model_changes
        @model_changes ||= payload_value('changes', 'model_changes')
      end

      def valid_payload?
        [user_id, actor_id, model_changes].all?(&:present?)
      end

      def find_agent(id)
        Account.current.agents.find_by(user_id: id)
      end

      def find_user(id)
        Account.current.users.find_by(id: id)
      end

      def actor_info
        actor = find_user(actor_id)
        {
          id: actor&.id,
          name: actor&.name || 'System',
          type: actor_type
        }
      end

      def skill_changes
        model_changes.slice(*SKILL_CHANGE_KEYS).symbolize_keys
      end

      def process_skill_changes(agent)
        central_payload = build_central_payload(agent, skill_changes)
        push_to_central(central_payload)
      end

      def fetch_skill_id_to_name_map(skill_ids)
        skills_data = ::SkillCore::Services::PublicInterface.load_skills(skill_ids)
        skills_data.to_h { |skill| [skill[:id], skill[:name]] }
      end

      def fetch_skill_id
        key = SKILL_CHANGE_KEYS.find { |key| skill_changes.key?(key.to_sym) }
        skill_changes[key.to_sym]
      end

      def skill_association
        skill_ids = fetch_skill_id
        return {} if skill_ids.blank?

        skill_id_to_name_map = fetch_skill_id_to_name_map(skill_ids)
        agent_skills.each do |skill|
          skill_id = skill['id']
          skill[:name] = skill_id_to_name_map[skill_id] if skill_id_to_name_map.key?(skill_id)
        end

        { 'skills' => agent_skills }
      end

      def agent_skills
        payload_value('associations', 'skills') || []
      end

      def build_central_payload(agent, changes)
        properties = agent.collect_properties_v2.merge(
          actor_payload: actor_info,
          action_epoch: payload_value('action_epoch'),
          central_operation: 'update',
          payload_type: 'agent_update'
        )

        properties[:central_changes][:model_changes] = changes
        properties[:event_info][:ip_address] = payload_value('event_info', 'ip_address')
        properties[:event_info][:message_uuid] = payload_value('event_info', 'message_uuid')
        properties[:event_uuid] = UUIDTools::UUID.timestamp_create.hexdigest

        { params: properties.deep_symbolize_keys, version: 2 }
      end

      def push_to_central(payload_hash)
        central_object = FreshpipeServices::PushToCentral.new(:central_v2)
        central_object.build_payload(payload_hash[:params])
        central_object.payload[:skip_payload_building] = true
        # Include the agent skill associations received from RouteIQ into the agent's associations
        central_object.payload[:payload][:associations].merge!(skill_association)
        central_object.perform(central_object.payload)
      end
    end
  end
end
