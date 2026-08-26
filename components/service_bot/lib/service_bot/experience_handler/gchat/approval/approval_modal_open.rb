# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      module Approval
        class ApprovalModalOpen
          include ServiceBot::ExperienceHandler::Gchat::ApprovalFinder

          TEMPLATE = :gchat_approval_modal
          EMPTY_CARD_RESPONSE = { actionResponse: { type: 'UPDATE_MESSAGE' }, cardsV2: [] }.freeze

          def initialize(params:)
            @params = params
          end

          def call
            ServiceBot::ExperienceHandler::Gchat::ResponseWrapper.wrap(perform)
          end

          private

          def perform
            return EMPTY_CARD_RESPONSE unless approval
            return EMPTY_CARD_RESPONSE if archived_ticket_approval?

            valid_approval? ? open_dialog : EMPTY_CARD_RESPONSE
          end

          def open_dialog
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: TEMPLATE,
              template_params: { submit_payload: dialog_submit_payload }
            ).gchat_experience_response.deep_symbolize_keys
          end

          def archived_ticket_approval?
            Account.current.ticket_archival? && approval.approvable_type.eql?(TicketConstants::ARCHIVED_TICKET_MODEL)
          end

          def valid_approval?
            !approval_status.in?(Itil::Approval::APPROVED_OR_REJECTED_OR_CANCELLED)
          end

          def approval_status
            @_approval_status ||= approval_peer_responded? ? approval_level_status : approval.approval_status
          end

          def approval_peer_responded?
            approval.approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
          end

          def approval_level_status
            approval.get_nth_level_approval_status(approval.approvable, approval.level_id)
          end

          def dialog_submit_payload
            ids = Array(preserved_context[:message_approval_ids] || preserved_context['message_approval_ids']).map(&:to_i).reject(&:zero?)
            ids = [approval.id] if ids.empty?
            { approval_id: approval.id, message_approval_ids: ids }
          end
        end
      end
    end
  end
end
