module Ticket
  class ArchivedTicketsBatchExportWorker < Ticket::TicketsBatchExportWorker
    def initialize(export_params)
      Rails.logger.info "Archived Ticket Export Input values #{export_params} for #{Account.current.id}, #{export_params[:data_export_id]}"
      @export_params = export_params
      @data_export = Account.current.data_exports.find(export_params[:data_export_id])
      @outer_batch_size = export_params[:outer_batch_size]
      @outer_batch_no = export_params[:outer_batch_no]
      @batch = export_params[:batch]
      @batch_size = export_params[:batch_size]
      @current_account ||= Account.current
      @s3_urls = export_params[:s3_urls]
    end

    def export_tkts_data
      begin
        set_current_user(export_params[:current_user_id])
        set_locale
        update_ticket_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:started])
        update_archived_export_outer_batch_status(@outer_batch_no, DataExport::EXPORT_BATCH_STATUS[:started])
        file_string = Sharding.run_on_replica { export_file }
        update_ticket_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:file_created])
        if single_batch?
          build_exp_file(file_string)
          perform_single_batch_export
        else
          build_batch_file(file_string, export_params[:format])
          update_ticket_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:file_uploaded])
          Rails.logger.info "Successfully written the files in Batch: #{@batch} for Ticket Export, account: #{Account.current.id} data_export_id: #{export_params[:data_export_id]}"
          update_ticket_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:completed])
          Rails.logger.info "Inner Batch Complete for list view - Acc - #{@current_account.id} - Batch size #{@batch_size}, Batch : #{@batch} Data Export: #{export_params[:data_export_id]}"
          if inner_batch_completed? && outer_batch_completed?
            Rails.logger.info "completing process for Archived Ticket Export, #{Account.current.id}, Batch size #{@batch_size}, Batch : #{@batch}, Data Export: #{export_params[:data_export_id]}"
            perform_export_completion
            BaseRedis::SpamWatcher.remove_key(get_archived_outer_batch_status_hash)
          end
        end
      rescue => e
        @data_export.failure!(e.message + "\n" + e.backtrace.join("\n"))
        BaseRedis::SpamWatcher.remove_key(get_batch_status_hash)
        BaseRedis::SpamWatcher.remove_key(get_archived_outer_batch_status_hash)
        Rails.logger.error "#{Account.current.id} Archived Ticket List Export process has been failed with error: #{e.message}"
        NewRelic::Agent.notice_error(e)
        send_email_on_failure
      end
    end

    private

    def single_batch?
      @outer_batch_size == 1
    end

    def build_batch_file(file_string, file_format = 'csv')
      file_name = "ArchivedTickets_#{@batch}.csv"
      @out_dir ||= "#{Rails.root}/tmp/#{Account.current.id}/archived_ticket_export/#{@data_export.id}"
      FileUtils.mkdir_p(@out_dir) unless File.exist?(@out_dir)
      file_path = File.join(@out_dir, file_name)
      write_csv_file(file_string, file_path)
      upload_in_s3(file_path, "#{Account.current.id}/archived_ticket_export/#{@data_export.id}/#{file_path.split('/').last}")
    end

    def update_ticket_export_batch_status(batch, status)
      Rails.logger.info "update_archived_ticket_export_batch_status : #{batch}, #{status}"
      batch_key = batch_export_redis_key('ArchivedTicketsBatchExport', batch)
      BaseRedis::SpamWatcher.add_to_hash(@data_export.archived_ticket_export_batch_status_hash, batch_key, status)
    end

    def inner_batch_completed?
      update_archived_export_outer_batch_status(@outer_batch_no, DataExport::EXPORT_BATCH_STATUS[:completed])
      true
    end

    def outer_batch_completed?
      outer_batch_status_hash = BaseRedis::SpamWatcher.get_full_hash(get_archived_outer_batch_status_hash)
      outer_batch_status_hash.size.eql?(@outer_batch_size) && outer_batch_status_hash.detect { |_key, val| DataExport::EXPORT_BATCH_STATUS.include?(val.to_i) }.nil?
    end

    def ticket_data(records = [], headers)
      # Reading the lego record from csv and forming the ticket-archival object.
      @records = records
      @s3_urls.each do |s3_url|
        archived_tickets = []
        Rails.logger.info("Error in export url from list view - #{Account.current}  Err link - #{s3_url['error_link']}") unless s3_url['record_link']
        CSV.new(URI.open(s3_url['record_link']), headers: true, liberal_parsing: true).each_slice(100) do |csv_rows|
          csv_rows.each do |lego_record|
            archived_tickets << Helpdesk::Archived::Ticket.load_archived_associations_for_export(lego_record)
          end
        end
        add_to_records(headers, archived_tickets)
      end
    end

    def build_exp_file(file_string)
      build_file(file_string, 'archived_ticket', export_params[:format])
    end

    def get_batch_status_hash
      @data_export.archived_ticket_export_batch_status_hash
    end

    def load_source_key(batch_no, file_format)
      "#{Account.current.id}/archived_ticket_export/#{@data_export.id}/ArchivedTickets_#{batch_no}.#{file_format}"
    end

    def load_destination_file_path(batch_no, file_format)
      "#{Rails.root}/tmp/#{Account.current.id}/archived_ticket_export/#{@data_export.id}/ArchivedTickets_#{batch_no}.#{file_format}"
    end

    def zip_file_path
      File.join(@out_dir, 'ArchivedTickets_Export.zip')
    end
  end
end
