# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module StaticActions
        class Group
          # For ticket list and approval actions in group scope: post "check your DM" in channel,
          # then post the same template (ticket list or approval list) in DM.
          class CheckDmThenDm
            include ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Payload

            def initialize(params:)
              @params = params
            end

            def call
              post_check_dm_in_channel
              post_action_response_in_dm
            end

            private

            def post_check_dm_in_channel
              ServiceBot::Actions::PostMessage.new(payload: check_dm_channel_payload).call
            end

            def check_dm_channel_payload
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :gchat_simple_message,
                template_params: { message: I18n.t('integrations.service_bot.gchat.post_dm_message') }
              ).channel_payload
            end

            # Posts the actual static-action response (ticket list, approval list,
            # or raise-a-ticket card -- whichever +Payload#message+ resolves to
            # for the current +action+) into the user's DM.
            def post_action_response_in_dm
              ServiceBot::Actions::PostMessage.new(payload: message.dm_payload).call
            end
          end
        end
      end
    end
  end
end
