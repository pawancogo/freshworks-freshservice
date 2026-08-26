# frozen_string_literal: true
module Export
  module CustomReports
    module ScheduleMigration
      class CrAnalyticsScheduleMigrationInitiator
    attr_accessor :status

    def initialize(account_id, s3_path = nil, s3_bucket = nil, debug_mode = false)
      @status = { init: 0, migration_completed: 1, activation_completed: 2 }
      @account_id = account_id
      @curr_status = status[:init]
      @s3_path = s3_path || "fs_report_migration/schedule_data/#{account_id}/schedule_ids.json"
      @s3_bucket = s3_bucket || S3_CONFIG[:reports_bucket]
      # raise new Error("invalid s3 path/bucket") unless valid?(@s3_path, @s3_bucket)
      @debug = debug_mode
    end

    def execute_schedule_migration(skip_migration = false, skip_activation = false, skip_cr_schedule_disable_action = false)
      Sharding.select_shard_of(@account_id) do
        Sharding.run_on_replica do
          account = Account.fetch_by_id(@account_id).make_current
          if account.access_only_analytics?
            Rails.logger.info("#{@account_id} - Skipping since its an analytics only account")
            return
          end
          unless skip_migration
            migrator = schedule_migration
            check_migration_completion(migrator)
            unless @curr_status == status[:migration_completed]
              Rails.logger.info("#{@account_id} - stopping schedule migration since the migration has failed")
              return
            end
          end
          unless skip_activation
            schedule_activator = schedule_activation
            check_activation_completion(schedule_activator)
            unless @curr_status == status[:activation_completed]
              Rails.logger.info("#{@account_id} - stopping schedule activation since the activation has failed")
              return
            end
          end
        end
        disable_custom_reports_schedule unless skip_cr_schedule_disable_action
      end
    end

    private

    def schedule_migration
      schedule_migrator = ScheduleMigrator.new({account_id: @account_id, debug_mode: @debug, should_activate_schedules: false})
      schedule_migrator.perform_migration
      schedule_migrator
    end

    def check_migration_completion(migrator)
      @curr_status = status[:migration_completed] if migrator.migration_completed?
    end

    def check_activation_completion(activator)
      @curr_status = status[:activation_completed] if activator.activation_completed?
    end

    def schedule_activation
      schedule_activator = Export::CustomReports::ScheduleMigration::ScheduleActivator.new({account_id: @account_id, s3_path: @s3_path, s3_bucket: @s3_bucket })
      schedule_activator.perform_activation
      schedule_activator
    end

    def disable_custom_reports_schedule
      Account.current.scheduled_tasks.by_schedulable_type('Itil::CustomReport').find_each do |scheduled_task|
        scheduled_task.mark_disabled.save!
      end
    end

    def valid?(path, bucket)
      CloudAdapter::Storage.exists?(path, bucket)
    end
      end
    end
  end
end
