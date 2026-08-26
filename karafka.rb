# frozen_string_literal: true

require 'middleware/karafka/configuration'

class KarafkaApp < Karafka::App
  setup do |config|
    config.kafka = KARAFKA_CONSUMER_CONFIG[:kafka]
    config.consumer_persistence = !Rails.env.development?
    config.initial_offset = KARAFKA_CONSUMER_CONFIG[:initial_offset]
  end

  # Initialize Karafka monitor and logger
  Karafka.monitor.subscribe(Karafka::LoggerListener.new)
  Karafka::App.logger.level = Rails.logger.level

  # IMPORTANT: When adding a new consumer_group in this file, ensure you also add a corresponding entry
  # in app/app_config/karafka_layer_mapping.yml within fs-docker.
  # Define consumer_groups based on SLA - low, medium, high
  #
  # Note: Initially max_retries was set to 1, but retry functionality was not working.
  # Since retry is now working, max_retries has been changed to 0 to maintain the same functionality
  # (no retries) as before.
  routes.draw do
    consumer_group :freshservice_medium_priority do
      topic :'freshservice-central-approval-v2' do
        consumer ApprovalsConsumer
        dead_letter_queue(max_retries: 0)
      end

      topic :'central-freshservice-v2-csat' do
        consumer Csat::SurveyConsumer
        dead_letter_queue(max_retries: 0)
      end
      topic :'freshservice-central-timesheet-v2' do
        consumer TimeTracking::TimeEntriesConsumer
        dead_letter_queue(max_retries: 0)
      end
      topic :'freshservice-ticket-skill' do
        consumer SkillCore::SkillsConsumer
        dead_letter_queue(max_retries: 1)
      end
      topic :'freshservice-skill-onboard-notification' do
        consumer SkillCore::SkillsConsumer
        dead_letter_queue(max_retries: 1)
      end
      topic :'freshservice-central-route-iq' do
        consumer SkillCore::SkillsConsumer
        dead_letter_queue(max_retries: 1)
      end
      topic :'freshservice-freddy-copilot' do
        consumer Freddy::CopilotConsumer
        dead_letter_queue(max_retries: 1)
      end
      topic :'ex-tfs-training-status' do
        consumer Freddy::CopilotConsumer
        dead_letter_queue(max_retries: 1)
      end
      topic :'ex-freddy-feature-onboard' do
        consumer Freddy::CopilotConsumer
        dead_letter_queue(max_retries: 1)
      end
      topic :'task-service-checklist' do
        consumer TaskManagement::ChecklistConsumer
        dead_letter_queue(max_retries: 0)
      end
      topic :'freshservice-cmdb-archive-v1' do
        consumer Itam::EntityChangeConsumer
        dead_letter_queue(max_retries: 1)
      end
      topic :'freshservice-cmdb-service-v1' do
        consumer Itam::EntityChangeConsumer
        dead_letter_queue(max_retries: 1)
      end
      topic :'freshservice-cmdb-hardware-v1' do
        consumer Itam::EntityChangeConsumer
        dead_letter_queue(max_retries: 1)
      end
      topic :'freshservice-cmdb-resource-v1' do
        consumer Itam::EntityChangeConsumer
        dead_letter_queue(max_retries: 1)
      end
      topic :'freshservice-cmdb-device-v1' do
        consumer Itam::EntityChangeConsumer
        dead_letter_queue(max_retries: 1)
      end
    end
    consumer_group :freshservice_migration_group do
      topic :'freshservice-ticket-skill-migration' do
        consumer SkillCore::SkillsConsumer
        dead_letter_queue(max_retries: 1)
      end
    end
    consumer_group :freshservice_ai_agent do
      topic :'bot-interactions' do
        consumer ServiceBot::BotInteractionConsumer
        dead_letter_queue(max_retries: 0)
      end
    end
    consumer_group :freshservice_ai_agent do
      topic :'ai_agent' do
        consumer AiAgentConsumer
        dead_letter_queue(max_retries: 1)
      end
    end
  end
end
