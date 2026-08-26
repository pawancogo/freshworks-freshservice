# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module V2
        module StaticActions
          module StaticActionsHelper
            include ServiceBot::Message::Scope

            def ask_user_to_check_dm_in_channel
              return if dm_scope?
              ServiceBot::Actions::PostMessage.new(payload: check_dm_payload).call
            end

            def check_dm_payload
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :msteams_redirect_to_tab,
                template_params: { message_tab_url: ServiceBot::FreddyCallbackHandlers::Msteams::DeepLinkUrlHelper.message_tab_url, message: I18n.t('answer_bot.templates.servicebot_tickets_and_approvals') }
              ).teams_channel_payload
            end
          end
        end
      end
    end
  end
end
