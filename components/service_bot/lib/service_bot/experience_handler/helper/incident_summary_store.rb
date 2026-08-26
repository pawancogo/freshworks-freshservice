# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Helper
      module IncidentSummaryStore
        MAX_RETRIES = 5
        SLEEP_DURATION = 1
        AGENT_STUDIO_MAX_RETRIES = 1
        AGENT_STUDIO_SLEEP_DURATION = 1
        def draft_key
          Redis::RedisKeys::PREFILLED_INCIDENT_SUMMARY % { account_id: @account.id, user_id: @user.id, conversation_id: conversation_id }
        end

        def messages
          default_messages = { "subject" => "", "conversation_summary" => "", "conversation_history" => [] }.to_json
          JSON.parse( BaseRedis.get_key(draft_key) || default_messages )
        end

        def conversation_history
          @conversation_history ||= begin
            return [] if (history = messages["conversation_history"]).blank?
            history.sort_by { |entry| entry["timestamp"] }.map do |entry|
              build_conversation_entry(entry)
            end
          end
        end

        def rendered_conversation_history
          return "" if conversation_history.empty?
          template = ERB.new(File.read(Rails.root.join("components/service_bot/app/views/service_bot/ticket_conv_history_template.html.erb")))
          template.result(binding).delete("\n")
        end

        def key_exists?
          BaseRedis.key_exists?(draft_key)
        end

        def wait_for_incident_form_fields
          max_retries, sleep_duration = incident_summary_wait_config
          max_retries.times do
            return yield(true) if key_exists?
            sleep(sleep_duration)
          end
          yield(false)
        end

        def fs_attachments
          @fs_attachments ||= ServiceBot::Utils::AttachmentRepository.new(params: context).saved_attachments
        end

        private

        def incident_summary_wait_config
          if Account.current.chat_ai_agent_studio_enabled?
            [AGENT_STUDIO_MAX_RETRIES, AGENT_STUDIO_SLEEP_DURATION]
          else
            [MAX_RETRIES, SLEEP_DURATION]
          end
        end

        def build_conversation_entry(entry)
          ServiceBot::Utils::ConversationEntryBuilder.new(params: @params, entry: entry, fs_attachments: fs_attachments).build
        end

        def attachments
          @attachments ||= messages.fetch("conversation_history", []).flat_map { |entry| entry.fetch("attachments", []) }
        end

        def context
          {
            channel_type: @channel_type,
            channel_unique_id: channel_unique_id,
            attachments: attachments
          }
        end
      end
    end
  end
end
