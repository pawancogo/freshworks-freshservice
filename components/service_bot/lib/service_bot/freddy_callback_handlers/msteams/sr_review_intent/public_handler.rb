# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module SrReviewIntent
        class PublicHandler
          include ServiceBot::FreddyCallbackHandlers::SrReviewHelper
          def initialize(params:)
            @params = params
            @account = Account.current
          end

          def call
            post_sr_review
          end

          private

          def post_sr_review
            ServiceBot::Actions::PostMessage.new(payload: post_sr_review_payload).call
          end

          def post_sr_review_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: @params[:channel_context],
              template: :teams_sr_review,
              template_params: template_params
            ).teams_channel_payload
          end
        end
      end
    end
  end
end
