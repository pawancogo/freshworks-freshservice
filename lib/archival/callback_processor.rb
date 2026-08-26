module Archival
  class CallbackProcessor
    include Helpdesk::Utils::LocaleMethods
    include Export::Util
    include Ticket::ExportCommonMethods

    def initialize(args)
      @data_export = Account.current.data_exports.find_by(token: args[:payload][:model_properties][:job_id])
      @current_user = User.find(@data_export.user_id).make_current
      @data_s3_urls = args[:payload][:model_properties][:links]
      @meta_data = JSON.parse(@data_export.meta)
      @export_type = @meta_data['export_type']
      @entity_type = BATCH_EXPORT_ARCHIVED_MODULES[0] if args[:payload_type].eql?('bulk_record_export_operation_completed')
    end

    def perform
      set_locale
      send("perform_#{@export_type}_export_#{@entity_type}")
    end

    def perform_list_view_export_archived_tickets
      begin
        Rails.logger.info "In List view export_#{@entity_type}_data"

        export_params = build_export_params
        outer_batch_size = calculate_outer_batch_size(@data_s3_urls.size, batch_size_limit)
        export_params[:outer_batch_size] = outer_batch_size

        process_batches(export_params)
      rescue => error
        Rails.logger.error "Error exporting archived data from LIST for #{@current_user.email}: #{error.message}"
        @data_export.failure!(error.message + "\n" + error.backtrace.join("\n"))
        send_email_on_failure
      ensure
        I18n.locale = I18n.default_locale
      end
    end

    def calculate_outer_batch_size(total_size, limit)
      (total_size / limit.to_f).ceil
    end

    def process_batches(export_params)
      outer_batch_no = 1
      first_outer_batch = true
      batch = 1
      @data_s3_urls.each_slice(batch_size_limit) do |s3_urls|
        if first_outer_batch || current_batch_completed?
          update_archived_export_outer_batch_status(outer_batch_no, DataExport::EXPORT_BATCH_STATUS[:enqueued])

          export_params.merge!(outer_batch_no: outer_batch_no, batch_size: 1, batch: batch, s3_urls: s3_urls)
          update_archived_ticket_export_batch_status(export_params[:batch], DataExport::TICKET_BATCH_EXPORT_STATUS[:enqueued])
          SidekiqWorker.enqueue(Export::TicketsBatchExport, export_params)

          first_outer_batch = false
          outer_batch_no += 1
          batch += 1
        end
      end
    end

    def current_batch_completed?
      loop do
        sleep 5
        completed = BaseRedis::SpamWatcher.get_full_hash(get_archived_inner_batch_status_hash).detect { |_key, val| DataExport::NON_COMPLETED_STATUSES.include?(val.to_i) }.nil?
        return true if completed
      end
    end

    def perform_account_export_archived_tickets
      begin
        Rails.logger.info "--- In Account export_#{@entity_type}_data ---"
        total_batch_size = @data_s3_urls.size
        export_params = {
          is_archived: true,
          data_export_id: @data_export.id,
          batch_size: total_batch_size,
          email: @current_user.email,
          entity_type: @entity_type
        }
        @data_s3_urls.each_slice(10) do |s3_urls|
          s3_urls.each_with_index do |s3_url, batch_no|
            next unless s3_url[:record_link]
            export_params[:s3_url] = s3_url[:record_link]
            export_params[:batch] = batch_no + 1
            send("update_#{@entity_type.to_s.singularize}_batch_status", export_params[:batch], DataExport::EXPORT_BATCH_STATUS[:enqueued])
            SidekiqWorker.enqueue(Export::BatchExportData, export_params)
          end
        end
      rescue => e
        Rails.logger.error "Error exporting archived data for #{@current_user.email}: #{e.message}"
        @data_export.failure!(e.message + "\n" + e.backtrace.join("\n"))
      end
    end

    def build_export_params
      export_params = {
        is_archived: true,
        format: 'csv',
        data_export_id: @data_export.id,
        current_user_id: @current_user.id,
        start_date: @meta_data['start_date'],
        end_date: @meta_data['end_date'],
        portal_url: @meta_data['portal_url'],
        portal_name: @meta_data['portal_name'],
        ticket_state_filter: 'created_at',
        export_fields: @meta_data['export_fields'],
        skip_fields_check: @meta_data['skip_fields_check']
      }
      export_params
    end

    def batch_size_limit
      DataExport::EXPORT_ARCHIVED_DATA_SPLIT_LIMIT
    end

    def find_iteration_batches(count)
      (count % DataExport::EXPORT_ARCHIVED_DATA_SPLIT_LIMIT) == 0
    end
  end
end