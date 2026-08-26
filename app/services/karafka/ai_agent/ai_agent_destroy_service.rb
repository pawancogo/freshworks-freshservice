# frozen_string_literal: true

module Karafka
  module AiAgent
    class AiAgentDestroyService < SyncService
      include Karafka::AiAgent::AiAgentCommonServices

      attr_reader :ai_agent

      def call
        @agent_id = model_properties['agent_id']
        ai_agent = ::AiAgent.find_by(account_id: account_id, agent_id: @agent_id)

        return log_skipped unless ai_agent

        ai_agent.destroy!
        log_success
      rescue ActiveRecord::RecordNotDestroyed => e
        log_failure(e)
        raise
      end

      private

      def log_skipped
        Rails.logger.warn("AiAgentDestroyService - No AiAgent found to delete for account_id=#{account_id} agent_id=#{@agent_id}")
      end

      def log_success
        Rails.logger.info("AI Agent Deleted: for account_id=#{account_id} agent_id=#{@agent_id}")
      end

      def log_failure(error)
        Rails.logger.error(
          "AiAgentDestroyService Failed: account_id=#{account_id} agent_id=#{@agent_id} " \
          "errors=#{error.record.errors.full_messages.join(', ')}"
        )
      end
    end
  end
end
