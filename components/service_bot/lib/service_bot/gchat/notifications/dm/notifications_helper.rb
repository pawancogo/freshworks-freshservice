# frozen_string_literal: true
module ServiceBot
  module Gchat
    module Notifications
      module Dm
        module NotificationsHelper
          def dm_thread_id
            {
              dm_thread_id: Account.current.servicebot_threads.non_auto_ticket.where( threadable: ticket,  channel: 'gchat').where('scope = ? OR scope IS NULL', '1').first&.thread_id
            }
          end

          def dm_thread_support?
            Account.current.va_summarize_enabled?
          end

          def user_handle(user)
            Account.current.system_user_from_cache.eql?(user) ? I18n.t('answer_bot.templates.system') : "@#{user.email.split('@').first}"
          end

          def ticket_reference_id
            {
              reference_id:  dm_thread_id[:dm_thread_id].blank? ? ServiceBot.thread_unique_ref_id(ticket.requester_id, ticket.display_id, 'ticket', 'dm') : nil
            }
          end

          def gchat_thread
            @gchat_thread ||= Account.current.servicebot_threads.non_auto_ticket.find_by(channel: 'gchat', threadable_id: ticket.id, scope: 'dm_scope')
          end
        end
      end
    end
  end
end
