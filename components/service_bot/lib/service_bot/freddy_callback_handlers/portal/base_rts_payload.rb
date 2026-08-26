# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      module BaseRtsPayload
        def rts_params
          {
            channel_name: @params[:channel_context][:rts_channel],
            ti: @params[:channel_context][:request_id],
            message: message_payload
          }
        end

        private

        def message_payload
          raise NotImplementedError, "#{self.class} must implement #message_payload"
        end
      end
    end
  end
end
