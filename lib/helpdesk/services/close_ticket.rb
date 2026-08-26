module Helpdesk
  module Services
    class CloseTicket
      attr_reader :ticket, :disable_notification

      def initialize(ticket, disable_notification,action=nil)
        @ticket = ticket
        @disable_notification = disable_notification
        @action = action
      end

      def do
        create_dashboard_activities
        close_associated_tasks
        cancel_approvals
        send_email_notifications if !@action.eql? :destroy
      end

      private

      def close_associated_tasks
        ticket.itil_tasks.non_completed_tasks.find_each(batch_size: 100) do |task|
          Task::TaskActionService.call(item: task, task_params: {status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]}, parent_obj: ticket, action: :update, skip_validation: true)
        end
      rescue => e
        Rails.logger.error("Error occured during close_associated_tasks for account #{ticket.account_id} - #{e.message} - #{e.backtrace}")
        NewRelic::Agent.notice_error(e)
      end

      def cancel_approvals
        return cancel_approvals_from_microservice if Account.current.approvals_writes_to_service? && Account.current.itsm_cancel_approvals?
        cancel_approvals_from_monolith
      end

      def cancel_approvals_from_microservice
        ::Approval::ApprovalActionService.call(parent_obj: ticket, action: :cancel_requested_approvals)
      end

      def cancel_approvals_from_monolith
        ticket.approvals.requested_approvals.find_each(batch_size: 100) do |approval|
          approval.cancel!
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
      end

      def create_dashboard_activities
        if @action.try(:to_sym).eql? :destroy
          ticket.create_deleted_activity
        else
          ticket.create_status_activity
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
      end

      def send_email_notifications
        return if disable_notification || ticket.spam? || ticket.deleted?
        ticket.notify_by_email(EmailNotification::TICKET_CLOSED)
        ticket.notify_watchers(::Ticket::TicketField::TicketStatus::CLOSED)
      rescue => e
        NewRelic::Agent.notice_error(e)
      end

    end # Close
  end
end