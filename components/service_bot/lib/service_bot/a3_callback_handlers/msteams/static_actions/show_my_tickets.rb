# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      module StaticActions
        class ShowMyTickets < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::A3CallbackHandlers::Msteams::TicketApprovalsData
          include ServiceBot::A3CallbackHandlers::Msteams::TicketActionButtons
          include ServiceBot::Helpers::AccountDomainHelper
          include ServiceBot::Message::PayloadTypeResolver

          TICKET_LIST_SIZE = 10
          AGENT_OPTION_I18N = %i[agent_option_message agent_option_sub_message assigned_to_me requested_by_me echo_assigned_to_me echo_requested_by_me].freeze

          def call
            v1_dm_path? ? post_v1_dm_message : post_message
          end

          private

          def v1_dm_path?
            !Account.current.msteams_v2_account?
          end

          def post_v1_dm_message
            ServiceBot::Actions::V1::PostMessage.new(payload: v1_dm_payload).call
          end

          def v1_dm_payload
            ServiceBot::Message::PayloadFactory.new(
              template: :agent_ticket_option,
              values: { query_info: status, translations: agent_option_translations(status) },
              to: channel_context&.dig(:user_email),
              params: payload_factory_params
            ).call
          end

          def agent_option_translations(query_info)
            AGENT_OPTION_I18N.index_with { |key| I18n.t("answer_bot.templates.#{key}", query_info: query_info) }
          end

          # ServiceBot::Message::PayloadFactory expects `channel_context` at the root
          # of params (for tenant id / email lookup), but A3 callbacks nest it under
          # `metadata.channel_context`.
          def payload_factory_params
            @params.merge(channel_context: channel_context || {})
          end

          def post_message
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            return ticket_not_found_payload if tickets.blank?

            template_params = build_tickets_json(tickets.first(TICKET_LIST_SIZE))
            build_message_payload(
              template: :agent_show_requested_tickets,
              template_params: template_params
            )
          end

          def ticket_not_found_payload
            build_message_payload(
              template: :text_message,
              template_params: { message: I18n.t('answer_bot.no_ticket_to_list') }
            )
          end

          def build_message_payload(template:, template_params:)
            if group_scope?
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: template,
                template_params: template_params
              ).teams_channel_payload
            elsif Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                template: template,
                template_params: template_params
              )
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: template,
                template_params: template_params
              ).teams_dm_payload
            end
          end

          def build_tickets_json(tickets_list)
            helpdesk_tickets_by_display_id = action_buttons_enabled? ? helpdesk_tickets_by_display_id(tickets_list) : {}
            tickets = tickets_list.map do |ticket|
              build_ticket_details(ticket, helpdesk_tickets_by_display_id)
            end
            {
              tickets: tickets,
              meta: {
                tickets_count: tickets_list.size,
                account_domain: account_domain,
                user_name: user_name
              },
              message: I18n.t(
                'answer_bot.tickets_show_message',
                user_name: user_name,
                query_info: status
              )
            }
          end

          def user_name
            @current_user.first_name(strip: true)
          end

          def status
            status_value = annotation_request_body[:status].to_s.downcase.presence
            return :open if status_value.blank?

            %w[open closed pending resolved].include?(status_value) ? status_value.to_sym : :open
          end

          def annotation_request_body
            @annotation_request_body ||= begin
              body = system_action_annotation&.dig(:request, :body)
              parsed = parse_json_body(body)
              parsed.is_a?(Hash) ? parsed.with_indifferent_access : {}.with_indifferent_access
            end
          end

          def build_ticket_details(ticket, helpdesk_tickets_by_display_id = {})
            ticket = ticket.with_indifferent_access
            display_id = ticket[:id].to_i
            {
              human_display_id: ticket[:human_display_id],
              display_id: display_id,
              subject: ticket[:subject],
              description: ticket[:description].to_s.truncate(200),
              icon_url: ticket[:icon_url],
              status: ticket.dig(:status, :name),
              assigned_to: responder_name(ticket[:responder]),
              requested_on: format_requested_on(ticket[:created_at]),
              ticket_link: ticket[:url].to_s,
              buttons: ticket_action_buttons(helpdesk_tickets_by_display_id[display_id])
            }.compact
          end

          def responder_name(responder)
            return 'None' unless responder.is_a?(Hash)
            responder.with_indifferent_access[:name].presence || 'None'
          end

          def format_requested_on(iso8601_string)
            return '' if iso8601_string.blank?
            time = Time.zone.parse(iso8601_string.to_s)
            date_format = (Date.current.year == time.year) ? '%a, %d %b' : '%a, %d %b, %y'
            "#{time.strftime(date_format)} #{I18n.t('at')} #{time.strftime('%H:%M %p')}"
          end
        end
      end
    end
  end
end
