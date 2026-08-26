# frozen_string_literal: true

module Ocs
  module Channel
    module DmScope
      class TemplateParamsBuilder
        attr_reader :params

        def initialize(params)
          @params = params.deep_symbolize_keys!
        end

        def ticket_created_params
          return ticket_params if stakeholder?
          ticket_params.tap do |hsh|
            hsh[:ocs_agent_actions] = ocs_agent_actions
            hsh[:callback_meta] = callback_meta
            hsh[:notification_type] = params[:notification_type]
            add_agent_params(hsh) if params[:notification_type].eql?('agent')
          end
        end

        def add_agent_params(hsh)
          hsh[:performer_name] = params[:performer_name]
        end

        def ticket_updated_params
          ticket_params.tap do |hsh|
            hsh[:action_id] = transformed_action_id
            hsh[:performer_name] = params[:performer_name]
            hsh[:error] = params[:error] if params[:error]
            hsh[:notification_type] = params[:notification_type]
            hsh[:callback_meta] = callback_meta if params[:callback_meta]
            add_agent_params(hsh) if params[:notification_type].eql?('agent')
          end
        end

        private

        def ticket_params
          ticket.as_blueprint(view: :service_bot_oncall_ticket, options: notify_options).deep_symbolize_keys!
        end

        def notify_options
          { notify_to: user, private_note_privilege: private_note_privilege?, shift_name: @params[:shift_name], private_note_text: @params[:private_note_text], error: @params[:error] }
        end

        def private_note_privilege?
          user.agent? && user.privilege?(:manage_tickets)
        end

        def user
          @_user ||= Account.current.users.find_by(email: @params[:user_email])
        end

        def stakeholder?
          params[:ocs_user_scope].eql?('stakeholder')
        end

        def ticket
          @_ticket ||= Account.current.tickets.find_by(display_id: @params[:ticket_display_id])
        end

        def callback_meta
          {
            notification_log_id: params.dig(:callback_meta, :notification_log_id),
            product: :freshservice # required while processing slack response in OCS - microservice
          }
        end

        def ocs_agent_actions
          { buttons: button_list }
        end

        def button_list
          return [] if resolve_case?
          return agent_button_list if params[:notification_type].eql?('agent')
          [:acknowledge, :resolve, :escalate]
        end

        def agent_button_list
          [:acknowledge, :resolve]
        end

        def resolve_case?
          !ticket.active?
        end

        # transform action_id from `escalate` to `resolve` if the ticket is already resolved
        def transformed_action_id
          return :resolve if resolve_case? && params[:action_id].eql?(:escalate)
          params[:action_id]
        end
      end
    end
  end
end
