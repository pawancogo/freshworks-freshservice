# frozen_string_literal: true
module ServiceBot
  module Msteams
    module Notifications
      module Group
        class TicketPropertyUpdate
          include ServiceBot::Helpers::AccountDomainHelper

          def initialize(params:)
            @params = params
          end

          def call
            send_ticket_update_notification
          end

          private

          def send_ticket_update_notification
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: group_context,
              template: :ticket_status_change_notification,
              template_params: template_params
            ).teams_channel_payload
          end

          def template_params
            ::Ticket::TicketBlueprint.render_as_hash(ticket, view: :channel_notification, root: :ticket, meta: meta)
                                     .merge(buttons: buttons_list)
          end

          def group_context
            {
              group_id: get_channel_id,
              channel_type: 'ms_teams'
            }
          end

          def get_channel_id
            Account.current.servicebot_mappings.msteams.find_by(mappable_id: ticket.group.id).external_group_id
          end

          def buttons_list
            ServiceBot::Msteams::ButtonsHelper.new(params: { ticket: ticket }).construct_buttons_list([:group_conversation_reply])
          end

          def meta
            {
              "message": message,
              "account_domain": account_domain
            }
          end

          def message
            title_message = {}.tap do |output|
              output['status'] = status_transition if ticket_properties[:status].present?
              output['priority'] = priority_transition if ticket_properties[:priority].present?
            end.map { |k, v| "#{k} #{I18n.t('answer_bot.from')} #{v}" }.to_sentence
            I18n.t('answer_bot.ticket_property_change',  event_performer: @params[:options][:event_performer], properties: title_message )
          end

          def ticket_properties
            @params[:options][:properties]
          end

          def status_transition
            I18n.t('answer_bot.ticket_property_transition', previous_state: status_name(ticket_properties[:status].first),
                                                              current_state: status_name(ticket_properties[:status].last)).squish.to_s
          end

          def status_name(status_id)
            Helpdesk::TicketStatus.status_names_from_cache(Account.current).to_h[status_id]
          end

          def priority_transition
            I18n.t('answer_bot.ticket_property_transition', previous_state: TicketConstants.translate_priority_name(ticket_properties[:priority].first),
                                                              current_state: TicketConstants.translate_priority_name(ticket_properties[:priority].last)).to_s
          end

          def ticket
            @ticket ||= Account.current.tickets.find(@params[:object_id])
          end
        end
      end
    end
  end
end
