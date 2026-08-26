# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module SrReviewIntent
        class PublicHandler
          include ServiceBot::FreddyCallbackHandlers::SrReviewHelper
          include ServiceBot::Message::Gchat::StreamingMessageHandler

          def initialize(params:)
            @params = params
            @account = Account.current
          end

          def call
            post_sr_review
          end

          private

          def post_sr_review
            post_or_update_message(payload)
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_sr_review,
              template_params: SrReviewIntent::RenderedTemplateParams.build(template_params)
            ).channel_payload
          end
        end
      end
    end
  end
end
