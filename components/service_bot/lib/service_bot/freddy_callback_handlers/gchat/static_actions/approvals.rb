# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module StaticActions
        module Approvals
          REQUESTER_LIST_SIZE = 6
          TICKET_CREATED_AT_FORMAT = '%a, %d %b, %Y at %I:%M %p'

          def show_my_approvals_params
            approvals = approvals_list_from_service
            return base_template_params.merge(gchat_context_switch_list_extras).merge(approval_list_empty_params) if approvals.blank?

            approvals_list = format_approvals_to_gchat_rows(approvals)
            base_template_params.merge(gchat_context_switch_list_extras).merge(
              message: I18n.t('answer_bot.approvals_show_message', user_name: User.current.first_name(strip: true)),
              approvals: approvals_list,
              approvals_count: approvals_list.size
            )
          end

          def approval_list_empty_params
            {
              message: I18n.t('integrations.service_bot.gchat.static_empty_approvals'),
              approvals: [],
              approvals_count: 0
            }
          end

          def format_approvals_to_gchat_rows(approvals)
            approval_hashes = approval_blueprint_hashes(approvals)
            approvals_to_gchat_rows(approval_hashes: approval_hashes, approvals: approvals)
          end

          def approval_blueprint_hashes(approvals)
            # Match Teams show_my_approvals: :channel_list only (no default_fields / Slack user-info path).
            Itil::ApprovalBlueprint.render_as_hash(
              approvals,
              view: :channel_list,
              root: :approvals,
              meta: { approvals_count: approvals.length }
            ).dig(:approvals) || []
          end

          def approvals_to_gchat_rows(approval_hashes:, approvals:)
            approval_list = approvals.respond_to?(:to_ary) ? approvals.to_ary : approvals
            approval_hashes.zip(approval_list).map do |h, approval|
              approval_row_for_gchat(approval_hash: h, approval: approval)
            end
          end

          def approval_row_for_gchat(approval_hash:, approval:)
            created_at_val = approval.respond_to?(:created_at) ? approval.created_at : nil
            created = format_approval_created_at(created_at_val)
            assigned_to = assigned_to_for_approval(approval_hash: approval_hash, approval: approval)
            {
              approval_id: approval_hash[:approval_id],
              human_display_id: approval_hash[:human_display_id],
              subject: approval_hash[:subject],
              created_at: created,
              ticket_url: gchat_approval_public_url(approval),
              requested_for_name: gchat_approval_requested_for_name(approval),
              approval_requested_by: approval.try(:user)&.name&.strip,
              assigned_to: assigned_to
            }.compact
          end

          # GChat is service-only for approvals (see +show_my_approvals_params+
          # which only ever calls +approvals_list_from_service+), so the local
          # +Itil::Approval+ shape is unreachable here -- we kept the
          # +Approval::Record::Base+ branch as the explicit happy-path and a
          # generic +.try+ fallback for any future approval shape (e.g. test
          # fixtures, downstream approval product changes).
          def gchat_approval_public_url(approval)
            if approval.is_a?(::Approval::Record::Base)
              approval.public_url
            else
              approval.try(:public_url)
            end
          end

          def gchat_approval_requested_for_name(approval)
            approvable = approval.try(:approvable)
            return unless approvable.is_a?(Helpdesk::Ticket)

            approvable.requested_for_user&.name&.strip
          end

          def assigned_to_for_approval(approval_hash:, approval:)
            return approval_hash[:assigned_to] if approval_hash.key?(:assigned_to)
            return unless approval.respond_to?(:approvable) && approval.approvable.present?
            approval.approvable.respond_to?(:responder) ? approval.approvable.responder&.name : nil
          end

          def format_approval_created_at(created_at)
            return nil unless created_at
            time = created_at.is_a?(String) ? Time.zone.parse(created_at) : created_at
            time&.strftime(TICKET_CREATED_AT_FORMAT)
          end

          def approvals_list_from_service
            ServiceBot::Approval::ServiceHandler.new(options: { per_page: REQUESTER_LIST_SIZE }).pending_approvals_with_meta[:approvals]
          end
        end
      end
    end
  end
end
