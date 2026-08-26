# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Msteams
      class TicketSurvey
        include ServiceBot::ExperienceHandler::Msteams::PayloadHelper

        def initialize(params:)
          @params = params
        end

        def call
          ServiceBot::Actions::MessagePayloadFactory.new(
            template: nil,
            template_params: template_params,
            context: @params[:channel_context]
          ).iframe_payload
        end

        private

        def template_params
          { link: payload[:survey_link] }
        end
      end
    end
  end
end
