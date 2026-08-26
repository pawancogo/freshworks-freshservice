# frozen_string_literal: true

module SkillCore
  class SkillComputationDelayWorker < BaseWorker
    sidekiq_options queue: :random_jobs, retry: 3

    TEAM_EMAIL_ADDRESSES = %w[amala.ray@freshworks.com naval.kishorebarthwal@freshworks.com balaji.saravanan1@freshworks.com himanshu.negi@freshworks.com]

    def perform(job_args = {})
      job_args.deep_symbolize_keys!
      account_id = job_args[:account_id]

      begin
        around_admin_shard_of(account_id) do |account|
          check_and_notify_computation_delay(account)
        end
      rescue => e
        Rails.logger.error "[SkillComputationDelayWorker] Exception for account #{account_id}: #{e.message}"
        raise e
      end
    end

    private

    def check_and_notify_computation_delay(account)
      skill_config = FreddyConfigs.agent_skills_config

      # Check if migration is still done but computation is not complete
      if skill_config[:is_migration_done] && !skill_config[:is_computation_done]
        Rails.logger.info "[SkillComputationDelayWorker] Computation incomplete after 48 hours for account #{account.id}. Sending notification emails."
        send_delay_notification_emails(account.id)
      else
        Rails.logger.info "[SkillComputationDelayWorker] Computation already completed for account #{account.id}. No notification needed."
      end
    end

    def send_delay_notification_emails(account_id)
      SkillCore::Mailer::SkillRoutingMailer.send_with_sidekiq(:computation_delay_notification, TEAM_EMAIL_ADDRESSES, account_id)
    end
  end
end
