# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module ServiceItems
        class V2PrivateHandler
          include ServiceBot::Message::Scope
          include ServiceBot::Message::PayloadTypeResolver

          def initialize(items:, params:)
            @items = items
            @params = params
          end

          def call
            ask_user_to_check_dm_in_channel
            post_item_suggestions_to_dm
          end

          private

          def ask_user_to_check_dm_in_channel
            return if dm_scope?
            ServiceBot::Actions::PostMessage.new(payload: check_dm_payload).call
          end

          def check_dm_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :msteams_redirect_to_tab,
              template_params: { message_tab_url: ServiceBot::FreddyCallbackHandlers::Msteams::DeepLinkUrlHelper.message_tab_url, message: I18n.t('answer_bot.templates.check_dm_msteams') }
            ).teams_channel_payload
          end

          def post_item_suggestions_to_dm
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            if Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(template: :service_items, template_params: template_values)
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :service_items,
                template_params: template_values
              ).teams_dm_payload
            end
          end

          def template_values
            ServiceBot::Msteams::TemplateValues::ServiceItems.new(params: template_params).call
          end

          def template_params
            {
              params: @params,
              result_items: @items,
              scope: 'DM'
            }
          end
        end
      end
    end
  end
end
