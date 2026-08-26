# frozen_string_literal: true
module ServiceBot
  module Msteams
    class FetchGroupTickets
      include ServiceBot::Helpers::AccountDomainHelper
      GROUP_TICKET_LIST_SIZE = 10

      def initialize(params:)
        @params = params
      end

      def call
        (valid_access? && fs_group_id.present? && tickets.present?) ? post_success_message : post_error_message
      end

      private

      def post_success_message
        ServiceBot::Actions::PostMessage.new(payload: payload).call
      end

      def payload
        ServiceBot::Actions::MessagePayloadFactory.new(
          template: :fetch_group_tickets,
          template_params: template_params,
          context: @params[:channel_context]
        ).teams_channel_payload
      end

      def template_params
        ::Ticket::TicketBlueprint.
          render_as_hash(
            tickets,
            view: :channel_agent_list,
            root: :tickets,
            meta:
              {
                tickets_count: tickets.length,
                account_domain: account_domain,
                message: I18n.t('portal.tickets.label'),
                action_id: 'FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_GROUP',
                event_type: @params[:channel_context][:event_type]
              }
          )
      end

      def valid_access?
        User.current.agent? && User.current.privilege?(:manage_tickets)
      end

      def tickets
        @tickets ||= Account.current.groups.find(fs_group_id).tickets.exclude_archived_ws.select([:id, :display_id, :subject, :ticket_type, :workspace_id]).visible.safe_send(:unresolved).order(id: :desc).limit(GROUP_TICKET_LIST_SIZE)
      end

      def post_error_message
        ServiceBot::Actions::PostMessage.new(payload: error_payload).call
      end

      def error_payload
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: @params[:channel_context],
          template: :simple_message_msteams,
          template_params: { message: error_message, weight: 'Default' }
        ).teams_channel_payload
      end

      def error_message
        case
        when !valid_access?
          I18n.t('answer_bot.do_not_have_privilege')
        when fs_group_id.blank?
          I18n.t('answer_bot.no_channel_associated')
        else
          I18n.t('answer_bot.no_tickets_assigned_to_group')
        end
      end

      def fs_group_id
        Account.current.servicebot_mappings.msteams.find_by(external_group_id: @params[:channel_context][:group_id])&.mappable_id
      end
    end
  end
end
