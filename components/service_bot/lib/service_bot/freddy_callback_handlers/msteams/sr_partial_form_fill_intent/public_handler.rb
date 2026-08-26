# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module SrPartialFormFillIntent
        class PublicHandler
          def initialize(params:)
            @params = params
          end

          def call
            post_form_fill_response
          end

          private

          def post_form_fill_response
            ServiceBot::Actions::PostMessage.new(payload: post_form_fill_payload).call
          end

          def post_form_fill_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :teams_sr_partial_form_fill,
              template_params: template_params
            ).teams_channel_payload
          end

          def template_params
            ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::TemplateParams.new(params: @params).call
          end
        end
      end
    end
  end
end
