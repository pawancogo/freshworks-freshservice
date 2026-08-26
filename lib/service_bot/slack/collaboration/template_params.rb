# frozen_string_literal: true

module ServiceBot
  module Slack
    module Collaboration
      class TemplateParams
        def initialize(context_item)
          @context_item = context_item
        end

        def template_params
          template_params = {
            initiator: User.current.first_name(strip: true),
            ticket: @context_item,
            view_all_fields_size: default_fields_size + custom_fields_size,
            attachments_size: attachments_size,
            due_by: format_due_by(@context_item.due_by),
            reply_message: ticket_reply_message
          }
          template_params.merge!({ service_request: ticket_info, user_handle: user_handle }) if service_request?
          template_params
        end

        private

        def service_request?
          @context_item.service_request?
        end

        def custom_fields_size
          service_request? ? service_request_info[:requested_catalog_item][:custom_fields].to_a.size : ticket_info[:custom_fields].size
        end

        def default_fields_size
          service_request? ? service_request_info[:default_fields].size : ticket_info[:default_fields].size
        end

        def ticket_info
          view_name = service_request? ? :service_bot_collab_ticket_requester_show : :incident_collab_ticket_agent_show
          @_ticket_info ||= Ticket::TicketBlueprint.render_as_hash(@context_item, view: view_name)
        end

        def service_request_info
          @_service_request_info ||= Ticket::TicketBlueprint.render_as_hash(@context_item, view: :service_bot_collab_ticket_agent_show)
        end

        def attachments_size
          ticket_info[:attachments].count { |attachment| attachment[:link].present? }
        end

        def format_due_by(due_by)
          return if due_by.blank?
          date_format = (Date.current.year == due_by.year) ? '%a, %d %b' : '%a, %d %b, %y'
          "#{DateTime.parse(due_by.iso8601).strftime(date_format)} #{I18n.t('answer_bot.templates.at')}#{DateTime.parse(due_by.iso8601).strftime('%l:%M %p')}"
        end

        def user_handle
          ServiceBot::Slack::UserInfo.new(params: { user_email: @context_item.requested_for_user.email }).call[:user_handle] || @context_item.requested_for_user&.name&.strip
        end

        def ticket_reply_message
          I18n.with_locale(Account.current.language || I18n.default_locale) do
            I18n.t("answer_bot.slack.ticket_collaboration_reply_message")
          end
        end
      end
    end
  end
end
