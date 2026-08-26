# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module SrPartialFormFillIntent
        class PublicHandler
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          def initialize(params:)
            @params = params
            @account = Account.current
          end

          def call
            post_form_fill_response
          end

          private

          def post_form_fill_response
            post_or_update_message(post_form_fill_payload)
          end

          def post_form_fill_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_sr_partial_form_fill,
              template_params: template_params
            ).channel_payload
          end

          def template_params
            @_template_params ||= ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFillIntent::TemplateParams.new(params: @params).call
          end
        end
      end
    end
  end
end
