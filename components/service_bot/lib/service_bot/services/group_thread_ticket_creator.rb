# frozen_string_literal: true

module ServiceBot
  module Services
    class GroupThreadTicketCreator
      include ServiceBot::Message::Slack::AutoTicketCreationMethods
      def initialize(params:)
        @params = params
      end

      def call
        return unless va_auto_incident_creation_enabled?
        return if skip_create_ticket? || user_query.blank?
        if ticket_service.execute
          create_servicebot_thread_mapping(ticket_service.ticket)
        elsif !ticket_service.valid?
          Rails.logger.warn("Auto ticket creation failed: #{ticket_service.errors}, thread_id: #{thread_id}")
        end
      rescue => e
        Rails.logger.error("Auto ticket creation error: #{e.message}, thread_id: #{thread_id}")
      end

      private

      def ticket_service
        @ticket_service ||= ServiceBot::Services::AutoTicketCreation.new(params: @params, user_query: user_query)
      end

      def skip_create_ticket?
        !parent_message? || excluded_intent? || existing_servicebot_thread? || responsible_ai_policy_violation?
      end

      def parent_message?
        @params.dig(:channel_context, :is_parent_message).eql?(true)
      end

      def excluded_intent?
        %w[smalltalk static_actions loading error].include?(intent_type.to_s)
      end

      def responsible_ai_policy_violation?
        freddy_response.dig(:intent_meta, :status) == 'RESPONSIBLE_AI_POLICY_VIOLATION'
      end

      def existing_servicebot_thread?
        ServicebotThread.exists?(
          account_id: Account.current.id,
          thread_id: thread_id,
          channel: :slack,
          scope: :group_scope
        )
      end

      def create_servicebot_thread_mapping(ticket)
        ServicebotThread.create!(
          user_id: user_id,
          threadable: ticket,
          thread_id: thread_id,
          channel: :slack,
          scope: :group_scope,
          meta: { auto_ticket: true }
        )
      end

      def user_id
        @params.dig(:channel_context, :user_id)
      end

      def user_query
        @params.dig(:channel_context, :markdown_text) || @params.dig(:responses, 0, :query_text) || ''
      end

      def thread_id
        @params.dig(:channel_context, :channel_thread_id)
      end

      def freddy_response
        @params[:responses][0]
      end

      def intent_type
        freddy_response[:intent_type]
      end
    end
  end
end
