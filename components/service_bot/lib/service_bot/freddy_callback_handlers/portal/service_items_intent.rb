# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class ServiceItemsIntent < BaseIntent
        def call
          items.present? ? post_message_to_handler : post_cant_find_anything
        end

        private

        def template_name
          :simple_message
        end

        def template_params
          { message: message_text }
        end

        def items
          @_items ||= ServiceBot::Intents::ServiceItems.new(first_response.merge(limit: size, conversation_id: @params[:conversation_id], message_id: @params[:message_id])).process
        end

        def size
          first_response[:intent_meta][:service_items].size
        end

        def post_cant_find_anything
          ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent.new(params: @params).call
        end
      end
    end
  end
end
