# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Slack
      module Change
        class AddReplyOrNote
          include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
          REPLY_HANDLERS = {
            add_reply: ServiceBot::ExperienceHandler::Slack::Change::AddReply,
            add_private_note: ServiceBot::ExperienceHandler::Slack::Change::AddPrivateNote
          }.with_indifferent_access

          def initialize(params:)
            @params = params
          end

          def call
            REPLY_HANDLERS[action_type].new(params: @params).call
          end

          private

          def action_type
            check_reply_note_type ? :add_private_note : :add_reply
          end

          def check_reply_note_type
            (state['chkbox_private_note'].present? && state['chkbox_private_note'].values.first['selectedOptions'].present?) || state['private_note'].present?
          end
        end
      end
    end
  end
end
