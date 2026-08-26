# frozen_string_literal: true
module ServiceBot
  module Slack
    module Notifications
      module Dm
        module NotificationsHelper
          def dm_thread_id
            {
              dm_thread_id: Account.current.servicebot_threads.non_auto_ticket.where( threadable: ticket,  channel: 'slack').where('scope = ? OR scope IS NULL', '1').first&.thread_id
            }
          end

          def dm_thread_support?
            Account.current.va_summarize_enabled? && Account.current.slack_dm_thread_support?
          end

          def user_handle(user)
            Account.current.system_user_from_cache.eql?(user) ? I18n.t('answer_bot.templates.system') : "@#{user.email.split('@').first}"
          end

          def ticket_reference_id
            {
              reference_id:  dm_thread_id[:dm_thread_id].blank? ? ServiceBot.thread_unique_ref_id(ticket.requester_id, ticket.display_id, 'ticket', 'dm') : nil
            }
          end

          def slack_thread_workspace_id
            slack_thread && (slack_thread.meta || {}).with_indifferent_access[:realm_workspace_id]
          end

          def slack_thread
            @slack_thread ||= Account.current.servicebot_threads.non_auto_ticket.find_by(channel: 'slack', threadable_id: ticket.id, scope: 'dm_scope')
          end

          def realm_workspace_id
            slack_thread_workspace_id || @workspace_id
          end
        end
      end
    end
  end
end
