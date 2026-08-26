# frozen_string_literal: true
module Export::CustomReports::ScheduleMigration
  class ScheduleDeletor < ScheduleMigrationBase
    def initialize(args)
      super(args)
      @schedule_ids = args[:schedule_ids] || []
      @report_widget_map = args[:report_widget_map] || {}
      @success_ids = []
      @failure_ids = []
    end

    def delete
      begin
        init_deletion_payload_data
        perform_deletion
        update_s3_data
      ensure
        Export::CustomReports::Helpers::AuthHelper.clear_thread_instance
      end
    end

    private

    def file_name_prefix
      "schedule_deletion"
    end

    def init_deletion_payload_data
      generate_data_from_s3
    end

    def generate_data_from_s3
      schedule_migrated_data = get_success_schedule_data_from_s3
      schedule_migrated_data.each do |data|
        @schedule_ids << data[:analytic_schedule][:id]
      end
    end

    def perform_deletion
      return if @schedule_ids.blank?
      count = 0
      @schedule_ids.each do |id|
        begin
          Rails.logger.info("#{Account.current.id} deleting schedule with id:#{id}")
          response = perform_schedule_action({options: {schedule_id: id}, payload: nil , type: '', action: :delete})
          @success_ids << id if response['message'] == 'Success'
          count += 1
          sleep(2) if count % 25 == 0
        rescue => e
          Rails.logger.error("#{Account.current.id}, An error occurred while deletion")
          @failure_ids << {
            schedule_id: id,
            error: e.message,
            trace: e.backtrace
          }
        end
      end
    end

    def update_s3_data
      schedule_migrated_data = get_success_schedule_data_from_s3
      shcedule_migrated_failure_data = get_failure_data_from_s3
      schedule_migration_activation_success_data = get_activation_success_data
      schedule_migration_activation_failure_data = get_activation_failure_data
      migration_data = {}
      migration_data[:success] = schedule_migrated_data.reject { |data| @success_ids.include?(data[:analytic_schedule][:id]) }
      migration_data[:failure] = shcedule_migrated_failure_data
      activation_data = {}
      activation_data[:success] = schedule_migration_activation_success_data.reject { |data| @success_ids.include?(data[:analytic_schedule][:id]) }
      activation_data[:failure] = schedule_migration_activation_failure_data.reject { |data| @success_ids.include?(data[:analytic_schedule][:id]) }
      put_to_s3_storage(migration_data, 'schedule', true)
      put_to_s3_storage(activation_data, 'schedule_activation', true)
      put_to_s3_storage({ failure: @failure_ids, success: @success_ids }, 'schedule_deletion')
    end

    private

    def get_failure_data_from_s3
      @s3_helper.fetch_data(@s3_helper.s3_cr_schedule_directory_path, 'schedule_failure.json', true)
    end

    def get_activation_success_data
      @s3_helper.fetch_data(@s3_helper.s3_cr_schedule_directory_path, 'schedule_activation_success.json', true)
    end

    def get_activation_failure_data
      @s3_helper.fetch_data(@s3_helper.s3_cr_schedule_directory_path, 'schedule_activation_failure.json', true)
    end
  end
end
