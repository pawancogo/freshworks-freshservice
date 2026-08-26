# frozen_string_literal: true

module ServiceBot
  module Message
    module Slack
      module AutoTicketCreationMethods
        def va_auto_incident_creation_enabled?
          return @va_auto_incident_creation_enabled if defined?(@va_auto_incident_creation_enabled)
          @va_auto_incident_creation_enabled = Account.current.mee_slack_auto_ticket_creation? &&
                                               group_whitelist_state.to_i == 1 &&
                                               Account.current.va_auto_incident_creation? &&
                                               Account.current.mee_agent_live_handover? &&
                                               Account.current.va_summarize_enabled? &&
                                               Account.current.mee_channel_form_filling_disabled? &&
                                               current_workspace.configs.dig('auto_incident_creation')
        end

        def sync_response_to_ticket(bot: false, reply: '')
          return unless va_auto_incident_creation_enabled? && auto_ticket.present?
          note = auto_ticket.notes.build(
            auto_ticket_note_attributes(bot: bot, reply: reply)
          )
          note.save_note
        rescue => e
          Rails.logger.error("Failed to save note to auto ticket #{auto_ticket.display_id}: #{e.message}")
        end

        def auto_ticket
          slack_thread&.threadable
        end

        def slack_thread
          @_slack_thread ||= ServicebotThread.auto_ticket.find_by(
            thread_id: @params.dig(:channel_context, :channel_thread_id),
            scope: :group_scope
          )
        end

        def get_live_help_url
          handover_config = Config.agent_handover_links&.config || {}
          channel = @params[:channel_context][:channel_type]&.to_sym
          handover_config.dig(channel, :agent_live_link)
        end

        def workspace_id
          @params.dig(:channel_context, :channel_unique_id)
        end

        def current_workspace
          ServiceBot::Slack::CurrentWorkspace.new(workspace_id: workspace_id)
        end

        def group_whitelist_state
          @params.dig(:channel_context, :group_whitelist_state)
        end

        def auto_ticket_note_attributes(bot: false, reply: '')
          {
            incoming: !bot,
            private: false,
            source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
            user_id: bot ? Account.current.system_user_from_cache.id : User.current.id,
            note_body_attributes: {
              body_html: bot ? add_bot_signature(reply) : reply
            }
          }
        end

        def add_bot_signature(reply)
          "#{reply}<p><br><em><small><u>Posted by Slack Servicebot</u></small></em></p>"
        end
      end
    end
  end
end
