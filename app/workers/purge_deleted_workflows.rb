# frozen_string_literal: true

class PurgeDeletedWorkflows < MigrationTemplates::TenantJobExecutor
  class << self
    def process_per_tenant(account, args)
      begin
        Rails.logger.info "[PURGE_JOB] inside process_per_tenant #{account.id}"
        ActsAsTenant.current_tenant = account

        account.workflows.where(get_purge_condition).find_in_batches(batch_size: 300) do |workflows|
          raise InfraAlertProcessor::DbBottleneckError if InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(args[:shard_name])
          process_deletion(workflows, account, args)
          sleep(3)
        end
      rescue => e
        Rails.logger.info "[PURGE_JOB][EXCEPTION] #{account.id} #{e.message}"
        Rails.logger.info "[PURGE_JOB][EXCEPTION] #{account.id} #{e.backtrace}"
        NewRelic::Agent.notice_error(InfraAlertProcessor::DbBottleneckError, description: "Skipping Workflow purge for Shard - #{args[:shard_name]} due to db replication lag") if e.is_a?(InfraAlertProcessor::DbBottleneckError)
      ensure
        ActsAsTenant.current_tenant = nil
      end
      args
    end

    def get_purge_condition
      ['deleted = true AND updated_at < (?)', (Time.zone.today - 14.days).to_s]
    end

    def process_deletion(workflows, account, args)
      workflows.each do |workflow|
        begin
          Rails.logger.info "[PURGE_JOB][DELETION_FAILED][#{account.id}] :: Workflow ID - #{workflow.id}" unless workflow.destroy
        rescue => e
          Rails.logger.info "[PURGE_JOB][DELETION_FAILED][#{account.id}] :: Workflow ID - #{workflow.id} :: Exception Message - #{e.message}"
          NewRelic::Agent.notice_error(e, description: "Exception on Workflow Purge :: Shard Name - #{args[:shard_name]} Account ID - #{account.id} :: Workflow ID - #{workflow.id} :: Exception Message - #{e.message}")
        end
      end
    end
  end
end
