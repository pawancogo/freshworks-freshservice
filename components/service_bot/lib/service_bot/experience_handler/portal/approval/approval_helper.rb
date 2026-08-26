# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Portal
      module Approval
        module ApprovalHelper
          def error_details
            if approval_already_completed?
              ['approval_already_completed', approval_completed_message, 409]
            else
              ['approval_action_failed', ::I18n.t('integrations.portal_template.approval_action_failed'), 400]
            end
          end

          def approval_completed_message
            ::I18n.t('integrations.portal_template.approval_already_completed', human_display_id: human_display_id, status: current_approval_status)
          end

          def human_display_id
            @_human_display_id ||= approvable.human_display_id
          end

          def current_approval_status
            ::Itil::Approval.translate_status_by_key(approval_status).downcase
          end

          def approval_status
            @_approval_status ||= approval_peer_responded? ? approval_level_status : approval.approval_status
          end

          def approval_peer_responded?
            approval.approval_status.eql?(::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
          end

          def approval_group_peer_responded?
            approval.group.status.eql?(::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
          end

          def approval_level_status
            approval_group_peer_responded? ? approval.chain.status : approval.group.status
          end

          def approvable
            @_approvable ||= approval.approvable
          end

          def approval
            @_approval ||= ::ServiceBot::Approval::ServiceHandler.new(approval_id: approval_id).approval
          end

          def approval_error_message
            @approval_resp&.response&.dig(:errors, 0, :message)
          end

          def approval_already_completed?
            approval_error_message == 'approval_already_completed'
          end

          def success_response
            ::ServiceBot::ExperienceHandler::Portal::Response.new(
              @params,
              data: {
                message: "Approval #{action} successfully",
                approval_id: approval_id,
                action: action
              }
            ).call
          end

          def failure_response
            error_code, error_message, response_code = error_details
            ::ServiceBot::ExperienceHandler::Portal::Response.new(
              @params,
              error: {
                code: error_code,
                message: error_message
              },
              response_code: response_code
            ).call
          end
        end
      end
    end
  end
end
