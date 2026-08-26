# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Common
      class TicketOwnershipMismatchIntent
        def initialize(params:)
          @params = params
          @account = Account.current
        end

        def call
          return if conversation_id.blank?

          BaseRedis.set_key_and_expiry(thread_other_user_involved_key, true, 48.hours.to_i)
        end

        private

        def conversation_id
          @params.dig(:metadata, :channel_context, :conversation_id).presence ||
            @params[:product_ticket_id].presence
        end

        def thread_other_user_involved_key
          Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % {
            account_id: @account.id,
            conversation_id: conversation_id.to_s
          }
        end
      end
    end
  end
end
