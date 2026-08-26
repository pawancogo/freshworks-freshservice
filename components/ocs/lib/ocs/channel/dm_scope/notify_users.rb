# frozen_string_literal: true

module Ocs
  module Channel
    module DmScope
      class NotifyUsers
        attr_reader :params

        def initialize(args)
          @params = args.deep_symbolize_keys!
        end

        def call
          send(params[:template])
        end

        def ticket_created_call(user_obj, notifier)
          ticket_created_message.new(
            payload: ticket_created_payload(user_obj, notifier),
            callback_meta: { notification_log_id: notifier[:notification_log_id] }
          ).call
        end

        def message_ticket_update(user_obj)
          ticket_updated_message.new(
            payload: ticket_update_payload(user_obj)
          ).call
        end

        private

        def notify_users_on_ticket_create
          params[:notify_to].each do |notifier|
            user_obj = users[notifier[:user_id]]
            next if user_obj.nil?
            user_obj.make_current
            ticket_created_call(user_obj, notifier)
          ensure
            User.reset_current_user
          end
        end

        # format: { user_id: <user_obj> }
        def get_user_select_params
          [:id, :name, :helpdesk_agent, :email]
        end

        def users
          @users ||= Account.current.users
                         .select(get_user_select_params)
                         .active(true)
                         .where(id: user_ids)
                         .index_by(&:id)
        end

        def user_ids
          if ticket_created_template
            params[:notify_to].collect { |i| i[:user_id] }
          else
            params[:notify_to].tap { |i| i.delete(params[:performer_id]) }
          end
        end

        def ticket_created_payload(user_obj, notifier)
          {
            ticket_display_id: params[:ticket_display_id],
            user_email: user_obj.email,
            notifier_name: user_obj.name,
            ocs_user_type: notifier[:type],
            shift_name: notifier[:shift_name],
            template: params[:template],
            channel_type: params[:channel_type],
            notification_type: params[:notification_type]
          }
        end

        def ticket_update_payload(user_obj)
          {
            ticket_display_id: params[:ticket_display_id],
            user_email: user_obj.email,
            shift_name: params[:shift_name],
            template: params[:template],
            channel_type: params[:channel_type],
            private_note_text: params[:private_note_text],
            action_id: params[:action_id],
            error: params[:error],
            action_response_code: params[:action_response_code],
            already_escalated_user_name: params[:already_escalated_user_name],
            performer_id: params[:performer_id]
          }
        end

        def ticket_created_message
          Message::TicketCreated
        end

        def ticket_updated_message
          Message::TicketUpdated
        end
      end
    end
  end
end
