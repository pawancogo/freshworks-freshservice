# frozen_string_literal: true

module ServiceBot
  module Slack
    module Notifications
      class DmHandler
        NOTIFICATION_HANDLERS = {
          welcome_message: ServiceBot::Slack::Notifications::Dm::WelcomeMessage,
          ticket_reply: ServiceBot::Slack::Notifications::Dm::TicketReply,
          ticket_note: ServiceBot::Slack::Notifications::Dm::TicketReply,
          ticket_confirmation: ServiceBot::Slack::Notifications::Dm::TicketConfirmation,
          ticket_status_change: ServiceBot::Slack::Notifications::Dm::TicketStatusChange,
          sr_approval: ServiceBot::Slack::Notifications::Dm::ApprovalNotification,
          change_approval: ServiceBot::Slack::Notifications::Dm::ApprovalNotification,
          ticket_survey: ServiceBot::Slack::Notifications::Dm::TicketSurvey
        }.with_indifferent_access

        def initialize(channel: :service_bot_slack, config_name:, object_id: nil, options: {})
          @channel = channel
          @config_name = config_name.to_sym
          @obj_id = object_id
          @options = options.deep_symbolize_keys!
        end

        def call
          return unless valid_notifier
          notify_to.make_current
          set_locale
          NOTIFICATION_HANDLERS[@config_name].new(params: { object_id: @obj_id, options: @options}).call
        end

        private

        def set_locale
          Helpdesk::Utils::LocaleMethods.set_locale
        end

        def notify_to
          @_notify_to ||= begin
                            case @config_name
                            when :ticket_status_change
                              ticket.requester
                            when :ticket_reply, :ticket_note
                              note.notable.requester
                            when :sr_approval, :change_approval
                              Account.current.users.find_by(id: @options[:approver_id])
                            when :welcome_message
                              Account.current.users.find_by(id: @options[:notifier_id])
                            when :ticket_confirmation
                              doer
                            when :ticket_survey
                              Account.current.users.find_by(id: @options[:user_id])
                            end
                          end
        end

        def valid_notifier
          notify_to && !notify_to.deactivated_user? && notify_to.email
        end

        def note
          Account.current.notes.visible.find_by(id: @obj_id)
        end

        def ticket
          Account.current.tickets.find_by(id: @obj_id)
        end

        def doer
          Account.current.users.find_by(id: @options[:doer_id]) || Account.current.system_user_from_cache
        end
      end
    end
  end
end
