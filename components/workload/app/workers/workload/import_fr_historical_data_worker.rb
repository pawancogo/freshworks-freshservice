# frozen_string_literal: true

module Workload
  class ImportFrHistoricalDataWorker < BaseWorker
    sidekiq_options queue: :workload_migration

    def perform(args)
      account = Account.current
      s3_file_path = args[:s3_file_path]
      import_csv(s3_file_path) do |issue_row|
        begin
          calendar_data = ResourceCalendar.find_by(entity_id: issue_row['id'], entity_type: 'ProjectTask')
          next if calendar_data.present? && (calendar_data.updated_at.utc > issue_row['updated_at'])
          Workload::ConstructResourceCalendar.new.perform(resource_calendar_args_for_task(issue_row, account.id))
        rescue => e
          Rails.logger.info "Error importing FR task in #{account.id}: #{issue_row['id']}, error: #{e.message}"
        end
      end
    end

    private

    def resource_calendar_args_for_task(issue_row, account_id)
      {
        entity_id: issue_row['id'].to_i,
        planned_start_date: issue_row['planned_start_date'],
        planned_end_date: issue_row['planned_end_date'],
        entity_type: 'ProjectTask',
        owner_id: issue_row['owner_id'].to_i,
        effort: issue_row['planned_effort'].to_i,
        account_id: account_id
      }
    end

    def import_csv(s3_key)
      local_file_path, temp_folder = create_local_file(s3_key)
      CSV.foreach(local_file_path, encoding: 'UTF-8', headers: true) do |rts_row|
        yield rts_row
      end
    ensure
      FileUtils.rm_rf(temp_folder)
    end

    def create_local_file(s3_key)
      temp_folder = Rails.root.join('tmp').join(SecureRandom.uuid)
      FileUtils.mkdir_p temp_folder
      file_path = temp_folder.join(s3_key.split('/').last)
      CloudAdapter::Storage.get_object(s3_key, S3_CONFIG[:temp_bucket]).get(response_target: file_path)
      [file_path, temp_folder]
    end
  end
end
