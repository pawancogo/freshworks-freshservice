# frozen_string_literal: true
module ServiceBot
  module Slack
    module Notifications
      module Dm
        module ApprovalNotificationResponseHelper
          def user_handles
            {}.tap do |output|
              output[:approval_requested_by_email_handler] = channel_user_info(email: approval.user.email) || approval_info[:approval_requested_by]
              output[:requested_for_handler] = approvable.is_a?(Helpdesk::Ticket) ? requested_handle_for_ticket : requested_handle_for_change
            end
          end

          def channel_user_info(email:)
            ServiceBot::Slack::UserInfo.new(params: { user_email: email }).call[:user_handle]
          end

          def ticket_planned_dates
            return unless approvable.is_a?(Itil::Change)
            {
              planned_end_date: format_datetime(approval_info[:end]),
              planned_start_date: format_datetime(approval_info[:start])
            }
          end

          def format_datetime(date)
            return unless date
            "#{format_date(date)} #{I18n.t('answer_bot.templates.at')} #{format_time(date)}"
          end

          def format_date(date)
            date_format = (Date.current.year == date.year) ? '%a, %d %b' : '%a, %d %b, %y'
            DateTime.parse(date.iso8601).strftime(date_format)
          end

          def format_time(date)
            DateTime.parse(date.iso8601).strftime('%H:%M')
          end

          def approval_info
            @_approval_info ||= Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail)
          end

          def approval_public_url
            Account.current.approvals_writes_to_service? ? approval.public_url : approval.public_url(approval.delegatee_id == User.current.id)
          end

          def requested_handle_for_ticket
            channel_user_info(email: approvable.requested_for_user.email) || approval_info[:requested_for]
          end

          def requested_handle_for_change
            channel_user_info(email: approvable.requester.email) || approval_info[:change_requester]
          end

          def template
            approvable.is_a?(Helpdesk::Ticket) ? servicebot_sr_template : :change_approval
          end

          def servicebot_sr_template
            Account.current.slack_context_enhancement_in_ticket_view? ? :servicebot_sr_approval_context_enhancement : :servicebot_sr_approval
          end

          def custom_fields
            approval_info[:custom_fields]
          end

          def attachments
            approval_info[:attachments]
          end

          def show_view_all_button?
            custom_fields.size > ServiceBot::MAX_OTHER_DETAILS || attachments.present?
          end

          def show_custom_fields_section?
            custom_fields.present? || attachments.present?
          end
        end
      end
    end
  end
end
