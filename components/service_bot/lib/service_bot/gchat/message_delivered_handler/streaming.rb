# frozen_string_literal: true

module ServiceBot
  module Gchat
    module MessageDeliveredHandler
      class Streaming < ServiceBot::MessageDeliveredHandler::Streaming
        GCHAT_RESOURCE_PREFIX = %r{\Aspaces/[^/]+/messages/}.freeze

        private

        def stream_id
          raw = @params.dig(:item, :ext_ch_msg_id)
          return raw if raw.blank?

          raw.to_s.sub(GCHAT_RESOURCE_PREFIX, '')
        end
      end
    end
  end
end
