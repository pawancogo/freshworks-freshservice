# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      class ServiceItemsIntent
        include ServiceBot::Message::Scope
        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::PrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::PublicHandler,
          cant_find_anything: ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent
        }.freeze

        def initialize(params:)
          @params = params
        end

        def call
          if Account.current.va_summarize_enabled? && dm_scope?
            post_cant_find_anything
          else
            items.present? ? HANDLER[type].new(params: @params, items: items).call : post_cant_find_anything
          end
        end

        private

        def items
          @_items ||= ServiceBot::Intents::ServiceItems.new(freddy_response.merge(limit: size, conversation_id: @params[:conversation_id], message_id: @params[:message_id])).process
        end

        def freddy_response
          @_freddy_response ||= @params[:responses][0]
        end

        def post_cant_find_anything
          HANDLER[:cant_find_anything].new(params: @params).call
        end

        def type
          return :public if group_scope?
          (dm_scope? || items.private_items_present?) ? :private : :public
        end

        def size
          freddy_response[:intent_meta][:service_items].size
        end
      end
    end
  end
end
