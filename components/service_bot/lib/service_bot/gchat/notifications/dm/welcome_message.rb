# frozen_string_literal: true
module ServiceBot
  module Gchat
    module Notifications
      module Dm
        class WelcomeMessage
          def initialize(params:)
            @params = params
            @workspace_id = @params.dig(:options, :workspace_id)
          end

          def call
            send_welcome_message
          end

          private

          def send_welcome_message
            ServiceBot::Actions::PostMessage.new(payload: welcome_payload).call
          end

          def welcome_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_welcome_message,
              template_params: template_params
            ).dm_payload
          end

          def template_params
            {
              message: I18n.t('answer_bot.educate_user', user_name: User.current.name)
            }.merge(quick_action_parameter_values)
          end

          def quick_action_parameter_values
            ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::EducateUserQuickActionParameters
              .template_parameter_values({})
          end

          def channel_context
            {
              user_email: User.current.email,
              channel_type: 'GCHAT',
              realm_workspace_id: @workspace_id
            }
          end
        end
      end
    end
  end
end
