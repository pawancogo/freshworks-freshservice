# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module A3ConversationResolver
      extend ActiveSupport::Concern

      HANDOFF_STATUS = 'HANDOFF'
      RESOLVED_STATUS = 'RESOLVED'

      included do
        after_commit :resolve_a3_conversation, on: :create
      end

      private

      def resolve_a3_conversation
        return unless Account.current&.chat_ai_agent_studio_enabled?
        return if conversation_id.blank?

        status = a3_resolve_status
        enqueue_a3_resolve_worker(conversation_id, status)
      rescue StandardError => e
        Rails.logger.error("A3ConversationResolver failed: id=#{id}, error=#{e.message}")
      end

      def a3_resolve_status
        respond_to?(:source) ? HANDOFF_STATUS : RESOLVED_STATUS
      end

      def enqueue_a3_resolve_worker(tenant_ticket_id, status)
        Rails.logger.info(
          "A3ConversationResolver: Enqueueing for tenant_ticket_id=#{tenant_ticket_id}, status=#{status}"
        )

        ServiceBot::A3TicketResolveWorker.perform_async({
          a3_ticket_id: tenant_ticket_id,
          status: status,
          account_id: Account.current.id,
          current_user_id: User.current&.id
        }.stringify_keys)
      end
    end
  end
end
