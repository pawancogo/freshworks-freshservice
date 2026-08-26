# frozen_string_literal: true

module Karafka
  module AiAgent
    class AiAgentUpsertService < SyncService
      include Karafka::AiAgent::AiAgentCommonServices

      attr_reader :ai_agent

      def call
        @ai_agent = find_or_initialize_agent
        assign_attributes

        ai_agent.save!
        log_success
      rescue ActiveRecord::RecordInvalid => e
        log_failure(e)
        raise
      end

      private

      def find_or_initialize_agent
        ::AiAgent.find_or_initialize_by(
          account_id: account_id,
          agent_id: agent_id
        )
      end

      def assign_attributes
        ai_agent.assign_attributes(agent_attributes)
        set_actor_attributes
      end

      def agent_attributes
        @agent_attributes ||= transform_ai_agent_model(
          model_properties,
          associations
        )
      end

      def agent_id
        @agent_id ||= agent_attributes.fetch(:agent_id)
      end

      def set_actor_attributes
        return unless payload.dig('actor', 'type') == 'user'

        actor_id = payload.dig('actor', 'id')
        ai_agent.created_by = actor_id if ai_agent.new_record?
        ai_agent.updated_by = actor_id
      end

      def log_success
        Rails.logger.info("AiAgent upserted: account_id=#{account_id} agent_id=#{agent_id}")
      end

      def log_failure(error)
        Rails.logger.error(
          "AiAgentUpsertService failed: account_id=#{account_id} agent_id=#{agent_id} " \
          "errors=#{ai_agent.errors.full_messages.join(', ')}"
        )
      end
    end
  end
end
