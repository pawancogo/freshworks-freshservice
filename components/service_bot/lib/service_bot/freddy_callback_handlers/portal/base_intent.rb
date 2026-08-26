# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class BaseIntent
        include BaseRtsPayload

        def initialize(params:)
          @params = params
          @current_account = Account.current
          @current_user = User.current
        end

        def call
          post_message_to_handler
        end

        private

        def post_message_to_handler
          ServiceBot::Rts::PushToRts.new(params: rts_params).call
        end

        def message_payload
          ServiceBot::Portal::MessagePayloadFactory.new(
            params: @params,
            template_name: template_name,
            template_params: template_params,
            mime_type: mime_type
          ).payload
        end

        # Subclasses should override these methods
        def template_name
          raise NotImplementedError, "Subclasses must implement template_name"
        end

        def template_params
          raise NotImplementedError, "Subclasses must implement template_params"
        end

        def mime_type
          'text/md'
        end

        def first_response
          @_first_response ||= @params[:responses]&.first || {}
        end

        def intent_meta
          @_intent_meta ||= first_response[:intent_meta] || {}
        end

        def message_text
          @_message_text ||= first_response[:message_text]
        end
      end
    end
  end
end
