# frozen_string_literal: true
module ServiceBot
  module Slack
    module Notifications
      module Dm
        class WelcomeMessage
          def initialize(params:)
            @params = params
            @workspace_id = @params.dig(:options, :workspace_id)
          end

          def call
            notify_slack
          end

          private

          def notify_slack
            ServiceBot::Actions::PostMessage.new(payload: welcome_message_payload).call
          end

          def welcome_message_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :simple_message,
              template_params: template_params
            ).dm_payload
          end

          def template_params
            {
              message: I18n.t('answer_bot.slack.educate_user',  user_name: notify_to.name )
            }
          end

          def notify_to
            @_notify_to ||= Account.current.users.find_by(id: @params[:options][:notifier_id])
          end

          def channel_context
            {
              user_email: notify_to[:email],
              channel_type: 'SLACK',
              realm_workspace_id: @workspace_id
            }
          end
        end
      end
    end
  end
end
