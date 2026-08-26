# frozen_string_literal: true
module Export::CustomReports::ScheduleMigration
  class ScheduleMigrationBase
    include ScheduleHelper
    def initialize(args)
      @account_id = args[:account_id]
      Account.current || initiate_current_account(@account_id)
      @s3_helper = Export::CustomReports::Helpers::S3ApiHelper
      @schedule_activation_status = args[:should_activate_schedules]
      @custom_report_ids = args[:custom_report_ids] || []
      @chart_map = {}
      @table_map = {}
    end

    def migrate(analytic_report_id, widget_id, payload, widget_type)
      migration_response = {}
      migration_response[:widget_type] = widget_type
      migration_response[:widget_id] = widget_id
      migration_response[:response] = []
      payload.each_slice(25) do |payload_batch|
        begin
          migration_response[:response] << perform_schedule_action({options: {report_id: analytic_report_id, widget_id: widget_id}, payload: {schedulesMeta: payload_batch}, type: 'widget', action: :post})
        rescue => e
          error_response = {
            error_code: 500,
            error_message: e.message
          }
          if e.instance_of?(RequestFailedError)
            error_response[:response] = e.get_error_response
          else
            error_response[:error_trace] = e.backtrace
            error_response[:response] = e.response if e.respond_to?(:response)
          end
          migration_response[:response] << {"failedSchedules" => [error_response]}
        end
      end
      migration_response
    end

    def push_data_to_s3(data)
      processed_data = process_data(data)
      put_to_s3_storage(processed_data)
      processed_data
    end

    def get_success_schedule_data_from_s3
      s3_helper.fetch_data(@s3_helper.s3_cr_schedule_directory_path, 'schedule_success.json', true)
    end

    def get_failure_schedule_data_from_s3
      s3_helper.fetch_data(@s3_helper.s3_cr_schedule_directory_path, 'schedule_failure.json', true)
    end

    protected

    attr_accessor :chart_map, :table_map, :s3_helper

    def get_migrated_success_data
      # dev test data
      # {
      #   "account_id": 1,
      #   "reports_meta": [
      #     {
      #       "itil_custom_reports_id": 14,
      #       "existingId": 130950,
      #       "analytics_creation_time": 1655824837965,
      #       "widgets": [867759, 4099122],
      #       "migrated_schedules": []
      #     },
      #   {
      #     "itil_custom_reports_id": 20,
      #     "existingId": 149178,
      #     "analytics_creation_time": 1655824846130,
      #     "widgets": [1136217, 1136218],
      #     "migrated_schedules": []
      #   },
      #   {
      #     "itil_custom_reports_id": 21,
      #     "existingId": 145932,
      #     "analytics_creation_time": 1655824849875,
      #     "widgets": [],
      #     "migrated_schedules": []
      #   },
      #   {
      #     "itil_custom_reports_id": 22,
      #     "existingId": 156349,
      #     "analytics_creation_time": 1655824851782,
      #     "widgets": [1427334, 4185545],
      #     "migrated_schedules": []
      #    } #,
      #   # {
      #   #   "itil_custom_reports_id": 23,
      #   #   "existingId": 155307,
      #   #   "analytics_creation_time": 1656650422153,
      #   #   "widgets": [1367947],
      #   #   "migrated_schedules": []
      #   # }
      #   ],
      #   "total_reports": 50
      # }.to_hash
      s3_helper.fetch_data(@s3_helper.send("s3_cr_migration_success_path"), Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME)
    end

    # data = {
    #   success: [
    #       {
    #         custom_report_id
    #         analytic_report_id
    #         widget_id
    #         analytic_schedule (errors will also be recorded in this field)
    #         widget_type
    #         schedule_id
    #       }
    #   ],
    #   failure: [
    #     {
    #       errorcode
    #       error_response
    #     }
    #   ]
    # }
    def put_to_s3_storage(data, file_prefix = nil, force_update = false)
      prefix = file_prefix || file_name_prefix
      path = s3_helper.s3_cr_schedule_directory_path
      Rails.logger.info("#{Account.current.id} - s3 data path: #{path} #{prefix}")
      Rails.logger.info("#{Account.current.id} - s3 data to be pushed: #{data}")
      s3_helper.put_data(data[:success], path, "#{prefix}_success.json", true) if force_update || data[:success].present?
      s3_helper.put_data(data[:failure], path, "#{prefix}_failure.json", true) if force_update || data[:failure].present?
    end

    private

    def initiate_current_account(acc_id)
      Sharding.select_shard_of(acc_id) do
        Account.fetch_by_id(acc_id).make_current
      end
    end

    def process_data(processed_data)
      data = {}
      data[:success] = []
      data[:failure] = []
      processed_data.each do |responses|
        responses[:widget_schedules].each do |response_batch|
          response_batch[:response].each do |schedule_response|
            schedule_response["migratedSchedules"].each do |migrated_schedule|
              report_schedule_id = get_report_schedule_id(response_batch[:widget_type], responses[:analytic_report_id], response_batch[:widget_id], migrated_schedule["createdBy"]["existingParentUserId"])
              data[:success] << schedule_s3_data([responses[:custom_report_id], responses[:analytic_report_id], response_batch[:widget_id], migrated_schedule, response_batch[:widget_type], report_schedule_id])
            end
            schedule_response["failedSchedules"].each do |migrated_schedule|
              report_schedule_id = get_report_schedule_id(response_batch[:widget_type], responses[:analytic_report_id], response_batch[:widget_id], migrated_schedule["scheduleConfigMeta"]["createdBy"]["existingParentUserId"]) if migrated_schedule["scheduleConfigMeta"] && migrated_schedule["scheduleConfigMeta"]["createdBy"]["existingParentUserId"]
              data[:failure] << schedule_s3_data([responses[:custom_report_id], responses[:analytic_report_id], response_batch[:widget_id], migrated_schedule, response_batch[:widget_type], report_schedule_id])
            end
          end
        end
      end
      data
    end

    def get_report_schedule_id(widget_type, analytic_report_id, widget_id, schedule_user_id)
      id_key = "#{analytic_report_id}_#{widget_id}_#{schedule_user_id}"
      (widget_type == 'chart') ? chart_map[id_key] : table_map[id_key]
    end
  end
end
