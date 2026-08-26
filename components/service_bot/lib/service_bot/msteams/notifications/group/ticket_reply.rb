# frozen_string_literal: true

module ServiceBot
  module Msteams
    module Notifications
      module Group
        class TicketReply
          include ServiceBot::Helpers::AccountDomainHelper

          def initialize(params:)
            @params = params
          end

          def call
            send_ticket_reply_notification
          end

          private

          def send_ticket_reply_notification
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: group_context,
              template: :ticket_note_notification,
              template_params: notify_params
            ).teams_channel_payload
          end

          def notify_params
            ::Ticket::NoteBlueprint.render_as_hash(note, view: :channel_notification, root: :note, meta: meta)
                                   .merge(translations: { note_type: I18n.t("answer_bot.templates.#{note_type}_note") })
                                   .merge(buttons: buttons_list)
          end

          def group_context
            { group_id: get_channel_id, channel_type: 'ms_teams' }
          end

          def meta
            {
              message: I18n.t("answer_bot.ticket_note_#{note_type}",  user_name: note.user.first_name(strip: true) ),
              account_domain: account_domain
            }
          end

          def buttons_list
            ServiceBot::Msteams::ButtonsHelper.new(params: { ticket: ticket }).construct_buttons_list([:group_conversation_reply])
          end

          def note
            @_note ||= Account.current.notes.visible.find_by(id: @params[:object_id])
          end

          def ticket
            @_ticket ||= note.notable
          end

          def get_channel_id
            Account.current.servicebot_mappings.msteams.find_by(mappable_id: ticket.group.id).external_group_id
          end

          def note_type
            case
            when note.email?
              :reply
            when note.note?
              case
              when note.private_note?
                :private
              when note.incoming
                :reply
              else
                :public
              end
            end
          end
        end
      end
    end
  end
end
