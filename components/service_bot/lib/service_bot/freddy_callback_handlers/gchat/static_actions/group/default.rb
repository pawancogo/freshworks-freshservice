# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module StaticActions
        class Group
          class Default
            def initialize(params:)
              @params = params
            end

            def call
              ask_user_to_check_dm
            end

            private

            def ask_user_to_check_dm
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end

            def payload
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :cant_find_anything_template_gchat,
                template_params: {
                  message: I18n.t('answer_bot.templates.raise_a_ticket_message'),
                  raise_ticket_portal_url: ServiceBot::Gchat::RaiseTicketPortalUrl.build(
                    user: User.current,
                    query_text: @params[:query_text],
                    trace_id: @params[:message_id],
                    conversation_id: @params[:conversation_id],
                    is_helpful: false
                  ),
                  feedback_controls: {}
                }
              ).channel_payload
            end
          end
        end
      end
    end
  end
end
