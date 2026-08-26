# frozen_string_literal: true

module SkillCore
  module ConfigHelper
    class << self
      def send_email_notifications_to_admins(changes)
        is_migrated_account_id = BaseRedis.sismember?(Redis::RedisKeys::SKILL_ROUTING_MIGRATED_ACCOUNT_IDS, Account.current.id)
        Rails.logger.info "[SkillRouting] - #{Account.current.id} is migrated account so cant send email notification" and return if is_migrated_account_id

        old_config, new_config = extract_config_changes(changes)

        notification_rules = {
          eligible: :skill_routing_eligible,
          is_computation_done: :skill_routing_computation_complete
        }

        notification_rules.each do |field, mailer_method|
          next unless !old_config[field] && new_config[field]

          send_email_to_admins(mailer_method)
        end
      rescue StandardError => e
        Rails.logger.error("[SkillRouting]: Error sending email notifications for account #{Account.current.id}: #{e.class} - #{e.message}")
      end

      def schedule_computation_delay_notification(changes)
        return unless skill_migration_completed?(changes)

        Rails.logger.info "[SkillRouting] Scheduling computation delay check for account #{Account.current.id} in 48 hours"
        SkillCore::SkillComputationDelayWorker.perform_in(48.hours, account_id: Account.current.id)
      rescue StandardError => e
        Rails.logger.error("[SkillRouting]: Error scheduling computation delay check for account #{Account.current.id}: #{e.class} - #{e.message}")
      end

      def extract_config_changes(changes)
        changes['config'].map { |c| (c || {}).with_indifferent_access }
      end

      private

      def send_email_to_admins(mailer_method)
        admin_emails = Account.current.account_managers.map(&:email)

        admin_emails.each_slice(30) do |email_list|
          SkillCore::Mailer::SkillRoutingMailer.send_with_sidekiq(mailer_method, email_list)
        end
      end

      def skill_migration_completed?(changes)
        return if changes['config'].blank?

        old_config, new_config = extract_config_changes(changes)
        !old_config[:is_migration_done] && new_config[:is_migration_done]
      end
    end
  end
end
