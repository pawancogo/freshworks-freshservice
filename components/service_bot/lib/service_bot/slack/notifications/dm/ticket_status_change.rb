# frozen_string_literal: true
module ServiceBot
  module Slack
    module Notifications
      module Dm
        class TicketStatusChange
          include ServiceBot::Slack::Notifications::Dm::NotificationsHelper

          def initialize(params:)
            @params = params
            @workspace_id = @params.dig(:options, :workspace_id)
          end

          def call
            send_ticket_status_change_notification
            post_resolved_emoji
          end

          private

          def send_ticket_status_change_notification
            return unless ticket && ticket.requester_id != doer.id
            ServiceBot::Actions::PostMessage.new(payload: ticket_status_change_payload).call
          end

          def ticket_status_change_payload
            dm_thread_support? ? gen_ai_notification : va_notification
          end

          def ticket
            @ticket ||= Account.current.tickets.find_by(id: @params[:object_id])
          end

          def channel_context
            {
              user_email: User.current.email,
              channel_type: 'SLACK',
              realm_workspace_id: realm_workspace_id
            }.compact
          end

          def buttons
            ServiceBot::Actions::ButtonsHelper.new(params: { ticket: ticket }).construct_buttons_list([:conversation_reply, :update_properties, :ticket_approval_status])
          end

          def doer
            @_doer ||= Account.current.users.find_by(id: @params[:options][:doer_id]) || Account.current.system_user_from_cache
          end

          def va_notification
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :ticket_status_change,
              template_params: template_params
            ).dm_payload
          end

          def gen_ai_notification
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context.merge(dm_thread_id).merge(ticket_reference_id),
              template: :slack_gen_ai_ticket_notification,
              template_params: gen_ai_template_params
            ).dm_payload
          end

          def gen_ai_template_params
            {
              parent_thread: dm_thread_id[:dm_thread_id].present?,
              message: ticket.requester.agent? ? I18n.t('answer_bot.slack.ticket_status_change', doer: user_handle(doer), from_value: "*#{template_params[:from_status]}*", to_value: "*#{template_params[:to_status]}*") : "*#{template_params[:to_status]}*",
              ticket_reference: I18n.t('answer_bot.slack.dm_thread_ticket_id_reference', subject: template_params[:subject].truncate(30), human_display_id: template_params[:human_display_id], ticket_link:  template_params[:ticket_link])
            }
          end

          def template_params
            ::Ticket::TicketBlueprint.render_as_hash(ticket, view: :service_bot_ticket_status_change, options: @params[:options].merge(notify_to: User.current))
                                     .merge({ doer_name: doer.name, buttons: buttons })
          end

          def emoji_thread_payload(servicebot_thread)
            {
              body: emoji_payload(servicebot_thread.meta['realm_id']),
              thread_id: servicebot_thread.thread_id
            }

          end
          def emoji_payload(realm_id)
            {
              "act_as": "bot",
              "realm_emoji_identifier": 'white_check_mark',
              "realm": "slack",
              "realm_channel_id": realm_id,
              realm_workspace_id: realm_workspace_id
            }
          end

          def post_resolved_emoji
            return if Account.current.mee_slack_auto_ticket_creation? && ticket.tags.exists?(name: ticket_tag)
            ServiceBot::Actions::PostEmoji.new(payload: emoji_thread_payload(service_bot_thread_group)).call if thread_has_realm_id?(service_bot_thread_group)
            ServiceBot::Actions::PostEmoji.new(payload: emoji_thread_payload(service_bot_thread_dm)).call if thread_has_realm_id?(service_bot_thread_dm)
            ServiceBot::Actions::PostEmoji.new(payload: scope_switch_emoji_payload(service_bot_thread_dm)).call if thread_has_realm_id?(service_bot_thread_dm) && service_bot_thread_dm.meta['channel_parent_thread_id'].present?
          end

          def service_bot_thread_group
            @_servicebot_thread_group ||= Account.current.servicebot_threads.non_auto_ticket.find_by(threadable: ticket, scope: 'group_scope')
          end
          def service_bot_thread_dm
            @_servicebot_thread_dm ||= Account.current.servicebot_threads.non_auto_ticket.find_by(threadable: ticket, scope: 'dm_scope')
          end

          def thread_has_realm_id?(service_bot_thread)
            service_bot_thread.present? && service_bot_thread.meta&.dig('realm_id').present?
          end

          def scope_switch_emoji_payload(servicebot_thread)
            {
              body: emoji_payload(servicebot_thread.meta['ext_channel_external_id']),
              thread_id: servicebot_thread.meta['channel_parent_thread_id']
            }
          end

          def ticket_tag
            handover_config = Config.agent_handover_links&.config || {}
            channel = :SLACK
            handover_config.dig(channel, :ticket_tag)
          end
        end
      end
    end
  end
end
