# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Portal
      module Approval
        class ApprovalAction
          include ApprovalHelper

          def initialize(params:)
            @params = params
          end

          APPROVAL_ACTION =
          {
            FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE: :approved,
            FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT: :rejected
          }.with_indifferent_access

          def call
            save_approval_action ? success_response : failure_response
          end

          private

          def save_approval_action
            @approval_resp = ::Approval::ApprovalActionService.call(
                params: {
                  id: approval_id,
                  approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[action],
                  remark: remark,
                },
                options: { client_type: :private, view: :private_index },
                action: :update_approval
              )
            @approval_resp.success?
          rescue => e
            Rails.logger.error("Error in ApprovalAction: #{e.message}")
            false
          end

          def remark
            @params.dig(:data, :approvals, :remark)
          end

          def action
            APPROVAL_ACTION[action_id]
          end

          def action_id
            @params[:action_id]
          end

          def approval_id
            @params.dig(:data, :approvals, :id)
          end
        end
      end
    end
  end
end
