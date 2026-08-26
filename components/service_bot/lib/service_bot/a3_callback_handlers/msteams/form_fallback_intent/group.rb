# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class FormFallbackIntent
        class Group < ServiceBot::A3CallbackHandlers::BaseIntent
          def call
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          private

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :teams_sr_partial_form_fill,
              template_params: template_params
            ).teams_channel_payload
          end

          def template_params
            TemplateParams.new(params: @params).call
          end
        end
      end
    end
  end
end
