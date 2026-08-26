# frozen_string_literal: true
module Helpdesk
  class ExportArchivedBatchDataWorker
    include HashUtil
    include SecurityNotification
    include Export::Util

    def initialize(params)
      Rails.logger.info "--- #{params[:entity_type].capitalize} -- In Helpdesk::ArchivedExportBatchDataWorker : #{params} --- for #{Account.current.id}"
      @batch = params[:batch]
      @batch_size = params[:batch_size]
      @file_size = DataExport::TICKET_BATCH_SIZE
      @email = params[:email]
      @current_account ||= Account.current
      @s3_url = params[:s3_url]
      @entity_type = params[:entity_type]
    end

    def export_data
      begin
        send("update_#{@entity_type.to_s.singularize}_batch_status", @batch, DataExport::EXPORT_BATCH_STATUS[:started])
        read_and_write_data_from_url
        if completed_all_batches?
          Rails.logger.info "In #{@entity_type}. Completing archived process for #{@current_account.id}, Batch-size : #{@batch_size}, Batch : #{@batch}"
          SidekiqWorker.enqueue(Export::CompleteExportWorker, {entity_type: @entity_type, email: @email, is_archived: true})
        end
      rescue => e
        load_archived_export
        @data_export.failure!(e.message + "\n" + e.backtrace.join("\n"))
        remove_archived_hash_values
        empty_batch_processing_queue
        Rails.logger.info "#{@current_account.id} Archived #{@entity_type} Export process has been failed with error: #{e.message}"
        NewRelic::Agent.notice_error(e)
      end
    end

    private

    def read_and_write_data_from_url
      batch_num = 0
      xml_condition = {recent_notes: TicketConstants::RECENT_NOTES_COUNT}
      Sharding.run_on_replica do
        CSV.new(URI.open(@s3_url), headers: true, liberal_parsing: true).each_slice(DataExport::TICKET_BATCH_SIZE) do |csv_rows|
          archived_data = []
          csv_rows.each do |row|
            archived_data << Helpdesk::Archived::Ticket.load_archived_associations_for_export(row)
          end
          xml_output = archived_data.to_xml(xml_condition)
          write_to_file("#{@entity_type.capitalize}#{@batch}_#{batch_num}.xml", xml_output)
          batch_num += 1
        end
        Rails.logger.info "Successfully written the Archived_#{@entity_type} files in Batch: #{@batch} for account: #{@current_account.id}"

        send("update_#{@entity_type.to_s.singularize}_batch_status", @batch, DataExport::EXPORT_BATCH_STATUS[:completed])

        update_entity_status(@entity_type.capitalize, @batch, (batch_num - 1))
      end
    end

    def write_to_file(filename, res_data)
      Rails.logger.info "Uploading file in s3 for #{filename} to account #{@current_account.id} Archived Export - #{@entity_type}"
      @out_dir ||= "#{Rails.root}/tmp/#{@current_account.id}"
      FileUtils.mkdir_p(@out_dir) unless File.exist?(@out_dir)
      file_path = File.join(@out_dir, filename)
      File.open(file_path, 'w') { |f| f.write(res_data) }
      s3_path = "#{@current_account.id}/#{file_path.split("/").last}"
      upload_in_s3(file_path, s3_path)
    end

    def update_entity_status(module_name, batch_itr, offset)
      Rails.logger.info "#{module_name} Batch - #{batch_itr} completed. No.of XMLs = #{offset} for account: #{@current_account.id}"
      load_archived_export
      status_key = batch_redis_key(module_name, batch_itr)
      BaseRedis::SpamWatcher.add_to_hash(archived_file_key, status_key, offset)
    end

    def completed_all_batches?
      all_batch_complete? && no_error_in_any_batch?
    end

    def all_batch_complete?
      archived_tickets_hash = BaseRedis::SpamWatcher.get_full_hash(account_archived_tickets_key)
      (archived_tickets_hash).detect { |_, val| val.to_i != DataExport::EXPORT_BATCH_STATUS[:completed] }.nil?
    end

    def no_error_in_any_batch?
      no_error = true
      @current_account ||= Account.current
      data_export = @current_account.data_exports.archived_data_backup.first
      no_error = false if data_export&.last_error
      no_error
    end
  end
end
