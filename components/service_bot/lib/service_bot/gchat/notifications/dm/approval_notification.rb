# frozen_string_literal: true
module ServiceBot
  module Gchat
    module Notifications
      module Dm
        class ApprovalNotification
          include ServiceBot::Gchat::Notifications::Dm::ApprovalNotificationResponseHelper
          LOG_PREFIX = '[ServiceBot::Gchat::Notifications::Dm::ApprovalNotification]'
          AGENT_SR_APPROVAL_BUTTONS = %w(approve reject conversation_reply approval_approval_status).freeze
          REQUESTER_SR_AND_CHANGE_APPROVAL_BUTTONS = %w(approve reject approval_approval_status).freeze
          AGENT_CHANGE_APPROVAL_BUTTONS = %w(approve reject conversation_change_reply approval_approval_status).freeze
          def initialize(params:)
            @params = params
          end

          def call
            send_approval_notification
          end

          private

          def send_approval_notification
            unless approval
              Rails.logger.warn(
                "#{LOG_PREFIX} approval_lookup_failed object_id=#{@params[:object_id].inspect} " \
                "writes_to_service=#{Account.current.approvals_writes_to_service?} " \
                "approver_id=#{@params.dig(:options, :approver_id).inspect}"
              )
              return
            end

            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: template,
              template_params: notify_params
            ).dm_payload
          end

          def notify_to
            Account.current.users.find_by(id: @params.dig(:options, :approver_id))
          end

          def notify_params
            {
              approval: approval_info,
              meta: { buttons: buttons, user_handles: user_handles, planned_dates: ticket_planned_dates, approval_public_url: approval_public_url },
              show_view_all_button: show_view_all_button?,
              show_custom_fields_section: show_custom_fields_section?
            }
          end

          def approval
            @_approval ||= begin
              primary = Account.current.approvals_writes_to_service? ? approval_from_service : approval_from_db
              primary || (Account.current.approvals_writes_to_service? ? approval_from_db : approval_from_service)
            end
          end

          def approval_from_service
            scopes = [ { name: 'by_product_id_or_id', arguments: { id: @params[:object_id] } } ]
            ServiceBot::Approval::ServiceHandler.new(approval_id: @params[:object_id]).approval(scopes: scopes)
          end

          def approval_from_db
            ServiceBot::Approval::ServiceHandler.new(approval_id: @params[:object_id]).itildesk_approval(scopes: [])
          end

          def approvable
            @_approvable ||= approval.approvable
          end

          def channel_context
            {
              user_email: notify_to[:email],
              channel_type: 'GCHAT'
            }
          end

          def buttons
            ServiceBot::Actions::ButtonsHelper.new(params: { approval: approval, ticket: approvable }).construct_buttons_list(buttons_list)
          end

          def buttons_list
            case
            when approvable.is_a?(Helpdesk::Ticket) && User.current.agent?
              AGENT_SR_APPROVAL_BUTTONS
            when approvable.is_a?(Itil::Change) && User.current.agent?
              AGENT_CHANGE_APPROVAL_BUTTONS
            else
              REQUESTER_SR_AND_CHANGE_APPROVAL_BUTTONS
            end
          end
        end
      end
    end
  end
end
