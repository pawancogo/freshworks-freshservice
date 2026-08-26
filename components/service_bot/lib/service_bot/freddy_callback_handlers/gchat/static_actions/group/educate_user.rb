# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module StaticActions
        class Group
          class EducateUser
            def initialize(params:)
              @params = params
            end

            def call
              post_educate_user_message_in_channel
            end

            private

            def post_educate_user_message_in_channel
              ServiceBot::Actions::PostMessage.new(payload: payload).call
            end

            def payload
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: @params[:channel_context],
                template: :gchat_educate_user,
                template_params: EducateUserQuickActionParameters.template_parameter_values(@params)
              ).channel_payload
            end
          end
        end
      end
    end
  end
end
