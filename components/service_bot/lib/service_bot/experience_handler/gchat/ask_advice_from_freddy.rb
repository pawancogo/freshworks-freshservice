# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      # Google Chat-flavoured wrapper around the cross-channel
      # +ServiceBot::ExperienceHandler::AskAdviceFromFreddy+. GChat is a
      # synchronous HTTP integration whose webhook expects a well-formed
      # FreshConnect envelope (+{ view: ... }+ / +{ type: 'VIEW_UPDATE', view: ... }+),
      # so we wrap the base handler's bare result through
      # +Gchat::ResponseWrapper+ before returning it.
      #
      # Slack and MS Teams use async workers and ignore the controller's
      # response body, so they continue to use the base handler unchanged.
      # Routed for GChat-only action ids in
      # +ServiceBot::Channel::ExperienceController::ACTION_HANDLERS[:gchat]+.
      class AskAdviceFromFreddy < ServiceBot::ExperienceHandler::AskAdviceFromFreddy
        def call
          ServiceBot::ExperienceHandler::Gchat::ResponseWrapper.wrap(super)
        end
      end
    end
  end
end
