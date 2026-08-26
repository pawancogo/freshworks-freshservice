# frozen_string_literal: true
module Export::CustomReports::ScheduleMigration
  class ScheduleMigrator < ScheduleMigrationBase
    def initialize(args)
      super(args)
      @debug_mode = args[:debug_mode]
      @migrated_data = nil
    end

    def perform_migration
      begin
        if migration_completed?
          Rails.logger.info("migration of schedules is completed for account #{Account.current.id}, hence skipping")
          return
        end
        if migration_partially_completed?
          Rails.logger.info("migration of schedules is partially completed for account #{Account.current.id}, please delete the migrated schedules to remigrate again")
          return
        end
        reports_migrated_data = get_migrated_success_data
        migrated_response = migrate_schedules(reports_migrated_data)
        @migrated_data = push_data_to_s3(migrated_response)
      rescue => e
        Rails.logger.info("#{@account_id} - An error occurred #{e}")
      ensure
        Export::CustomReports::Helpers::AuthHelper.clear_thread_instance
      end
    end

    def migration_completed?
      @migrated_data ||= {success: get_success_schedule_data_from_s3}
      schedule_count_to_be_migrated = multiple_schedules_count
      @migrated_data[:success].length == (schedule_count_to_be_migrated * 2)
    end

    private

    def migration_partially_completed?
      @migrated_data ||= {success: get_success_schedule_data_from_s3}
      schedule_count_to_be_migrated = multiple_schedules_count
      @migrated_data[:success].length > 0 && (@migrated_data[:success].length != (schedule_count_to_be_migrated * 2))
    end

    # rubocop:disable MCop/CopDisableFinder, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
    def migrate_schedules(migrated_data)
      if migrated_data[:reports_meta].blank?
        Rails.logger.info("#{@account_id} - reports meta is empty, hence skipping")
        return
      end
      total_migration_response_array = []
      migrated_data[:reports_meta].each do |migrated_report|
        begin
          next if migrated_report[:widgets].blank?
          report = Account.current.custom_reports.find(migrated_report[:itil_custom_reports_id])
          chart_payloads = []
          tabular_payloads = []
          widget_ids = migrated_report[:widgets].sort
          report.scheduled_tasks.each do |schedule|
            next if migrated_report[:migrated_schedules].include?(schedule.id)
            populate_payloads(schedule, migrated_report[:existingId], widget_ids, chart_payloads, tabular_payloads)
          end
          next if chart_payloads.blank? && tabular_payloads.blank?
          Rails.logger.info("#{@account_id} - schedule_payload for chart widget #{migrated_report[:existing_id]} - #{widget_ids[0]}: #{chart_payloads}")
          Rails.logger.info("#{@account_id} - schedule_payload for tabular widget #{migrated_report[:existing_id]} - #{widget_ids[1]}: #{tabular_payloads}")
          next if @debug_mode
          total_migration_response_array << execute_migration(migrated_report[:existingId], report.id, widget_ids, chart_payloads, tabular_payloads)
        rescue => e
          Rails.logger.error("#{Account.current.id} - An error occurred while performing schedule_migration #{e}")
          migrated_report[:widgets].each do |w_id|
            total_migration_response_array << {
              analytic_report_id: migrated_report[:existingId],
              custom_report_id: migrated_report[:itil_custom_reports_id],
              widget_schedules: [
                {
                  widgets: w_id,
                  widget_type: "",
                  response: {
                    "failedSchedules" => [
                      {
                        error: e.message,
                        error_trace: e.backtrace
                      }
                    ]
                  }
                }
              ]
            }
          end
        end
      end
      total_migration_response_array
    end
    # rubocop:enable MCop/CopDisableFinder, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

    def populate_payloads(schedule, analytic_report_id, widget_ids, chart_payloads, tabular_payloads)
      chart_payload = construct_payload(schedule, 'chart')
      chart_map["#{analytic_report_id}_#{widget_ids[0]}_#{chart_payload[:createdBy][:existingParentUserId]}"] = schedule.id
      tabular_payload = construct_payload(schedule, 'tabular')
      table_map["#{analytic_report_id}_#{widget_ids[1]}_#{chart_payload[:createdBy][:existingParentUserId]}"] = schedule.id
      chart_payloads << chart_payload
      tabular_payloads << tabular_payload
    end

    def construct_payload(schedule, chart_type)
      time_format = Account.current.system_user_from_cache.time_format
      payload = Export::CustomReports::RequestObjects::Schedule.render_as_hash({ schedule: schedule, schedule_type_format: chart_type }, view: :create, should_activate_schedule: @schedule_activation_status, time_format: time_format)
      payload
    end

    # data format of every entry in total response array.
    # {
    #   analytic_report_id,
    #   custom_report_id,
    #   widget_schedules: [
    #     {
    #       widget_type,
    #       widget_id,
    #       response
    #     }
    #   ]
    # }
    def execute_migration(analytic_report_id, custom_report_id, widget_ids, chart_payloads, tabular_payloads)
      obj = {}
      obj[:analytic_report_id] = analytic_report_id
      obj[:custom_report_id] = custom_report_id
      obj[:widget_schedules] = []
      obj[:widget_schedules] << migrate(analytic_report_id, widget_ids[0], chart_payloads, 'chart')
      obj[:widget_schedules] << migrate(analytic_report_id, widget_ids[1], tabular_payloads, 'tabular')
      obj
    end

    def file_name_prefix
      "schedule"
    end

    def multiple_schedules_count
      total = 0
      reports_migrated_data = get_migrated_success_data
      if reports_migrated_data.present?
        reports_migrated_data[:reports_meta].each do |migrated_report|
          begin
            next if migrated_report[:widgets].blank?
            report = Account.current.custom_reports.find(migrated_report[:itil_custom_reports_id])
            report.scheduled_tasks.each do |schedule|
              next if migrated_report[:migrated_schedules].include?(schedule.id)
              total += 1
            end
          rescue => e
            Rails.logger.error("#{Account.current.id} An error occurred while calculating the count #{e}")
          end
        end
      end
      total
    end
  end
end
