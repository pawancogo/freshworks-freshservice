# frozen_string_literal: true

module Ocs
  module Channel
    module DmScope
      class ResponseHandler
        attr_reader :params

        def initialize(args)
          @params = args
          set_request_store
        end

        def call
          return unless valid_channel_type?
          return unless ticket && performer
          return update_channel_with_error_details unless valid_ocs_ticket?
          process_action
        end

        private

        def valid_ocs_ticket?
          validate
          ticket.errors.messages.empty?
        end

        def validate
          ticket.errors.add(:ticket, I18n.t('ticket.oncall.invalid_ticket')) unless ticket.oncall_ticket?
          ticket.errors.add(:ticket, I18n.t('ticket.oncall.deleted_ticket', action: params[:action_id])) if ticket.deleted?
          ticket.errors.add(:status, I18n.t('ticket.oncall.resolved_ticket', status_name: ticket.status_name.downcase, action: params[:action_id])) if invalid_resolve?
        end

        def process_action
          send(params[:action_id])
        end

        def acknowledge
          already_acknowledged? ? update_channel : acknowledge_and_update_channel
        end

        def resolve
          already_resolved? ? update_channel : resolve_and_update_channel
        end

        def escalate
          update_channel_hook_and_send_notification
        end

        def acknowledge_and_update_channel
          ticket.acknowledged_by = performer
          ticket.save ? update_channel_hook_and_send_notification : update_channel_with_error_details
        end

        def update_channel_hook_and_send_notification
          update_channel_hook
          notify_others
        end

        def resolve_and_update_channel
          ticket.skip_closure_rules = true
          ticket.update(status: ::Ticket::ApiTicketConstants::RESOLVED) ? update_channel_hook_and_send_notification : update_channel_with_error_details
        end

        def already_acknowledged?
          ticket.acknowledged_by
        end

        def already_resolved?
          !ticket.active?
        end

        def ticket_update_error
          ticket.errors.messages
        end

        def invalid_resolve?
          already_resolved? && !params[:action_id].eql?('resolve')
        end

        def ticket
          @_ticket ||= Account.current.tickets.find_by(display_id: params[:ticket_display_id])
        end

        def performer
          @_performer ||= Account.current.users.active(true).find_by(id: params[:performer_id])&.make_current
        end

        def set_request_store
          Current::Ocs.ocs_triggered!
        end
      end
    end
  end
end
