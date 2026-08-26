# frozen_string_literal: true

module Ocs
  module Channel
    class TicketsController < Ticket::TicketsController
      include ::Channel::Internal::InternalServicesConcern
      skip_before_action :check_privilege, raise: false
      skip_before_action :ticket_permission?, only: [:acknowledge]

      include SlackServicesConcern
      include MsTeamsServicesConcern

      before_action :oncall_ticket?, unless: :skip_oncall_check?
      before_action :load_action_performed_user, :set_request_store, only: [:acknowledge, :resolve, :process_slack, :process_teams]
      before_action :set_current_user, only: [:acknowledge, :resolve]

      # PUT api/channel/internal/ocs/tickets/{ticket_id}/acknowledge
      def acknowledge
        @item.acknowledged_by = @user
        @item.save ? head(:ok) : render_errors(@item.errors)
      end

      # PUT api/channel/internal/ocs/tickets/{ticket_id}/resolve
      def resolve
        @item.skip_closure_rules = true
        @item.update(status: ::Ticket::ApiTicketConstants::RESOLVED) ? head(:ok) : render_errors(@item.errors)
      end

      def assign_agent
        return head(:conflict) unless agent_group_matches?
        Rails.logger.info(" Before schedule_round_robin_for_agents ticket statuses are : spam : #{@item.spam?} , deleted : #{@item.deleted?} , responder_id : #{@item.responder_id}, account_id : #{Account.current.id}")
        return head(:ok) if @item.spam? || @item.deleted? || @item.responder_id?

        if irp_group_trigger_enabled? && @item.group.intelligent_assignment_enabled?
          enqueue_intelligent_assignment
          head(:ok)
        else
          @item.schedule_round_robin_for_agents
          @item.save ? head(:ok) : render_errors(@item.errors)
        end
      end

      private

      def set_request_store
        Current::Ocs.ocs_triggered!
      end

      def load_action_performed_user
        @user = User.find_by(id: params[cname][:performed_by])
        head(:forbidden) unless @user && @user.is_not_deleted?
      end

      def set_current_user
        @user.make_current
      end

      # System should have permission to acknowledge/resolve the ticket
      def verify_ticket_permission
        true
      end

      # Ocs tries to find an oncall agent for a group and if there are none it fallbacks to round-robin/IRP in FS for that same group.
      # But between this delta there is a probablity that the ticket group get changed by some workflow.
      def agent_group_matches?
        Rails.logger.info(
          "agent_group_matches? - params: #{params} , gId: #{params[:group_id]}, item.gId : #{@item.group_id}")
        Rails.logger.info("agent_group_matches? : #{@item.group_id == params[:group_id].to_i}")
        params[:group_id].blank? ? false : @item.group_id == params[:group_id].to_i
      end

      def irp_group_trigger_enabled?
        Account.current.itsm_irp_group_trigger? && Account.current.route_iq_enabled?
      end

      def enqueue_intelligent_assignment
        Ticket::IntelligentAssignWorker.perform_async({
          ticket_id: @item.display_id,
          account_id: @item.account_id,
          acts_as_tenant: true,
          system_action: true
        })
      end

      def feature_name
        :oncall_scheduling
      end

      def oncall_ticket?
        return if @item.oncall_ticket?
        render_base_error("#{@item.human_display_id} is not oncall_ticket", :conflict)
      end

      def notify_channels_permitted_params
        params.require(cname).permit(:notification_type, to: [:user_id, :notification_log_id, :type, :shift_name])
      end

      def enqueue_notification_handler(channel_type, template)
        SidekiqWorker.enqueue(ChannelNotificationWorker::TicketCreated, notification_handler_args(channel_type, template))
      end

      def enqueue_response_handler(channel_type, template, permitted_params)
        SidekiqWorker.enqueue(ChannelNotificationWorker::TicketUpdated, response_handler_args(channel_type, template, permitted_params))
      end

      def notification_handler_args(channel_type, template)
        {
          channel_type: channel_type,
          ticket_display_id: @item.blank? ? params[:id] : @item.display_id,
          notify_to: notify_channels_permitted_params[:to],
          template: template,
          notification_type: fetch_actual_notification_type(notify_channels_permitted_params[:notification_type])
        }
      end

      def response_handler_args(channel_type, template, permitted_params)
        {
          ticket_display_id: @item.blank? ? params[:id] : @item.display_id,
          notify_to: permitted_params[:notify_to],
          template: template,
          action_id: permitted_params[:action_id],
          performer_id: @user.id,
          performer_response_url: permitted_params[:performer_response_url],
          channel_type: channel_type,
          notification_type: fetch_actual_notification_type(permitted_params[:notification_type])
        }.tap do |hsh|
          response_handler_args_teams(hsh, permitted_params) if channel_type.eql?(:ms_teams)
        end
      end

      def fetch_actual_notification_type(notification_type)
        return notification_type if notification_type == 'preview' || notification_type == 'agent'
        'group'
      end

      def test_notification?
        params[:notification_type].present? && params[:notification_type].to_s.casecmp('preview').zero?
      end

      def skip_oncall_check?
        action_name.eql?('process_slack') || action_name.eql?('process_teams') || test_notification?
      end

      def load_object
        return if test_notification?
        super
      end
    end
  end
end
