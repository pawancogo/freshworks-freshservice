# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      module Change
        class AddReplyOrNote
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          REPLY_HANDLERS = {
            add_reply: ServiceBot::ExperienceHandler::Msteams::Change::AddReply,
            add_private_note: ServiceBot::ExperienceHandler::Msteams::Change::AddPrivateNote
          }.with_indifferent_access

          def initialize(params:)
            @params = params
          end

          def call
            REPLY_HANDLERS[action_type].new(params: @params).call
          end

          private

          def action_type
            payload['is_private_note'].present? ? :add_private_note : :add_reply
          end
        end
      end
    end
  end
end
