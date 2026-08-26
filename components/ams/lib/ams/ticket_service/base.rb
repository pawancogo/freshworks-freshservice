# frozen_string_literal: true

module Ams
  class TicketService
    class Base
      include Ticket::TicketActions
      include DateTimeFormatter
      include TicketHelper
      include Constants
      include Helper::NoteHelper

      def initialize(params)
        @params = params
        @current_account ||= ::Account.current
      end

      def call
        raise NotImplementedError, 'Missing Method Implementation'
      end

      private

      def ticket_params
        tkt_params = @params.slice(:subject, :status, :priority, :responder_id, :department_id)

        tkt_params[:group_id] = group_id if @params[:group_id].present?
        if @current_account.urgency_impact_present?
          tkt_params[:urgency] = @params[:urgency] if @params[:urgency].present?
          tkt_params[:impact] = @params[:impact] if @params[:impact].present?
        end

        tkt_params.merge!(fetch_category_data(@params.slice(:category, :sub_category, :item_category))) if @current_account.features_included?(:default_category) && @params[:category].present?
        tkt_params
      end

      # TODO: Ams - Alert Rules Cleanup - Remove :note support
      def note_params
        @params[:notes] || @params[:note]
      end

      def tag_params
        @params[:tags]
      end

      # Handle custom fields and return ticket object
      def handle_ticket_custom_fields(ticket_obj)
        ticket_obj.custom_field ||= {}
        return ticket_obj if @params[:custom_fields].blank?

        Ams::TicketService::CustomFieldsService.new(
          ticket: ticket_obj,
          custom_fields: @params[:custom_fields],
          workspace_id: workspace_id
        ).call
      end

      def handle_workflow_actions(ticket_obj)
        return ticket_obj if @params[:workflow_actions].blank?

        Ams::TicketService::WorkflowActionsService.new(
          ticket: ticket_obj,
          workflow_actions: @params[:workflow_actions],
          workspace_id: workspace_id
        ).call
      end

      # Check if group exists else assign nil
      def group_id
        ticket_workspace.groups_from_cache.detect { |group| group.id == @params[:group_id].to_i }&.id
      end

      def ticket_workspace
        @ticket_workspace ||= @current_account.workspaces_from_cache_by_display_ids[workspace_id]
      end

      def workspace_id
        @ticket ? @ticket.workspace_id : @params[:workspace_id].to_i
      end
    end
  end
end
