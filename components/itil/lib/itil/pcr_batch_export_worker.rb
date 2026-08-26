# frozen_string_literal: true
module Itil
  class PcrBatchExportWorker
    require 'axlsx'
    include ::Export::Util
    include ::ExportCsvUtil
    include Itil::ExportCommonMethods
    include Itil::Export::ExportHelper
    include Helpdesk::Utils::LocaleMethods

    attr_accessor :export_params, :data_export, :per_page, :batch, :batch_size, :batch_pages

    DATE_TIME_PARSE = [:created_at, :updated_at, :completed_at, :planned_start_date, :planned_end_date]

    def initialize(export_params)
      export_params[:type] = export_params[:export_type] # For querying in itilFilter
      @current_account ||= Account.current
      Rails.logger.info "Itil Export Input values #{export_params} for #{@current_account.id}, #{export_params[:data_export_id]}"
      @export_params = export_params
      @data_export = @current_account.data_exports.find(export_params[:data_export_id])
      @per_page = export_params[:per_page]
      @batch = export_params[:batch]
      @batch_size = export_params[:batch_size]
      @batch_pages = export_params[:batch_pages]
      @export_type = export_params[:export_type]
      @fields = export_params[:export_fields] || {}
    end

    def export_itil_data
      begin
        init_workspace_context
        set_current_user(export_params[:current_user_id])
        set_locale
        update_itil_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:started])
        file_string = Sharding.run_on_replica { export_file }
        update_itil_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:file_created])
        if single_batch?
          build_exp_file(file_string)
          perform_single_batch_export
        else
          build_batch_file(file_string, export_params[:format])
          update_itil_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:file_uploaded])
          Rails.logger.info "Successfully written the files in Batch: #{@batch} for #{export_module_name} Export, account: #{@current_account.id} data_export_id: #{export_params[:data_export_id]}"
          update_itil_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:completed])
          if completed_multiple_batches?
            Rails.logger.info "completing process for #{export_module_name} Export, #{@current_account.id}, Batch size #{@batch_size}, Batch : #{@batch}, Data Export: #{export_params[:data_export_id]}"
            perform_export_completion
          end
        end
      rescue => e
        @data_export.failure!(e.message + '\n' + e.backtrace.join('\n'))
        BaseRedis::SpamWatcher.remove_key(get_batch_status_hash)
        Rails.logger.info "#{@current_account.id} #{export_module_name} Export process has been failed with error: #{e.message}"
        NewRelic::Agent.notice_error(e)
        send_email_on_failure
      end
    end

    private

    def export_file
      strip_formula_injection_header
      send("#{export_params[:format]}_export")
    end

    def strip_formula_injection_header
      export_params[:export_fields].each { |k, v| export_params[:export_fields][k] = strip_formula_injection(v) }
    end

    def csv_export
      csv_hash = export_params[:export_fields]
      record_headers = export_params[:skip_fields_check] ? export_params[:export_fields].keys.sort : delete_invisible_fields
      csv_string = CSVBridge.generate do |csv|
        csv_headers = record_headers.collect { |header| header.ends_with?("_#{@current_account.id}") ? unescape_html(csv_hash[header]) : csv_hash[header] }
        csv << csv_headers
        itil_data(csv, record_headers)
      end
      csv_string
    end

    def xlsx_export
      @xls_hash = export_params[:export_fields]
      @headers = export_params[:skip_fields_check] ? export_params[:export_fields].keys.sort : delete_invisible_fields
      @records = itil_data(@headers)
      xl_package = Axlsx::Package.new
      wb = xl_package.workbook
      wb.add_worksheet(name: 'Sheet_0') do |sheet|
        sheet.add_row @headers.collect { |header| @xls_hash[header] }
        @records.each do |record|
          sheet.add_row record
        end
      end
      xl_package
    end
    alias_method :xls_export, :xlsx_export

    def itil_data(records = [], headers)
      @records = records
      @batch_pages.times do
        add_to_records(headers, fetch_es_itil_data)
        export_params[:page] += 1
      end
      @records
    end

    def add_to_records(headers, items)
      @records ||= []
      ActiveRecord::Associations::Preloader.new(records: Array(items), associations: preload_associations).call
      items.each do |item|
        record = []
        headers.each do |val|
          data = process_val(val, item)
          record << escape_html(strip_formula_injection(data))
        end
        @records << record
      end
    end

    def preload_associations
      ["#{@export_type}_state".to_sym, :itil_module_status, :requester, :group, :owner, :department]
    end

    def delete_invisible_fields
      headers = get_fields_keys
      headers.delete_if { |header_key| !allowed_fields.include?(header_key) }
      headers
    end

    def get_fields_keys
      headers = @fields.keys
      headers.delete(Itil::ItilModelExtension::HEADING)
      headers
    end

    def process_val(val, item)
      value = val.split("__")
      val = value.last
      fetch_value_data(value, val, item)
    end

    def fetch_value_data(value, val, item)
      data = get_data_from_item(val, item)
      process_value_data(data, value, val)
    end

    def get_data_from_item(val, item)
      if val == 'status_name'
        item.status_name(true)
      else
        change_export? ? item.field_value(val, :value_as_str) : item.safe_send(val)
      end
    end

    def change_export?
      @export_type == 'change'
    end

    def process_value_data(data, value, val)
      if cf_translation_applicable?(val)
        CustomTranslate.label(data)
      elsif planning_field?(value)
        data.try(:description)
      elsif custom_date_parse?(val, data)
        export_datetime_format(data)
      else
        data
      end
    end

    def cf_translation_applicable?(val)
      allowed_fields[val].eql?('custom_dropdown') || allowed_fields[val]&.starts_with?('nested_')
    end

    def planning_field?(value)
      value.length > 1
    end

    def custom_date_parse?(val, data)
      (DATE_TIME_PARSE.include?(val.to_sym) || allowed_fields[val] == 'custom_date') && data.present?
    end

    def allowed_fields
      @allowed_fields ||= begin
        Hash[*(export_fields.collect do |key|
          [key[:value], key[:type]].concat( nested_fields_values(key) )
        end).flatten]
      end
    end

    def export_fields
      get_export_fields(@current_workspace, @export_type)
    end

    def nested_fields_values(key)
      return [] unless key[:type] == 'nested_field'
      key[:levels].collect { |lvl| [lvl[:name], lvl[:field_type] ] }
    end

    def fetch_es_itil_data
      @es_filter_obj = Itil::ItilEsFilter.new(export_params)
      @es_filter_obj.filter(export_params[:advanced_data_hash].present?)
    end

    def single_batch?
      @batch_size == 1
    end

    def get_batch_status_hash
      @data_export.itil_export_batch_status_hash
    end

    def completed_multiple_batches?
      @batch_size > 1 && all_batch_complete? && no_error_in_any_batch?
    end

    def all_batch_complete?
      BaseRedis::SpamWatcher.get_full_hash(get_batch_status_hash).detect { |_key, val| DataExport::NON_COMPLETED_STATUSES.include?(val.to_i) }.nil?
    end

    def no_error_in_any_batch?
      return false if @data_export&.last_error
      true
    end

    def perform_single_batch_export
      update_itil_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:file_uploaded])
      deliver_export_email
      update_itil_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:completed])
      BaseRedis::SpamWatcher.remove_key(get_batch_status_hash)
    end

    def build_exp_file(file_string)
      build_file(file_string, @export_type, export_params[:format])
    end

    def build_batch_file(file_string, file_format = 'csv')
      file_format = file_format.eql?('xls') ? 'xlsx' : file_format
      file_name = get_file_name(@batch, file_format)
      @out_dir ||= "#{Rails.root}/tmp/#{@current_account.id}/#{@export_type}_export/#{@data_export.id}"
      FileUtils.mkdir_p(@out_dir) unless File.exist?(@out_dir)
      file_path = File.join(@out_dir, file_name)

      # supported file_formats - csv, xlsx
      if file_format.eql?('xlsx')
        file_string.serialize(file_path)
      else
        write_csv_file(file_string, file_path)
      end
      upload_in_s3(file_path, "#{get_storage_path}/#{file_name}")
    end

    def perform_export_completion
      begin
        Rails.logger.info "#{@export_type} perform_export_completion acc: #{@current_account.id}, data_export_id: #{export_params[:data_export_id]}"
        # File creation
        get_files_from_s3
        zip_all_files(zip_file_path)
        update_export_entry(DataExport::EXPORT_STATUS[:file_created])

        # File upload to S3
        upload_attachment
        update_export_entry(DataExport::EXPORT_STATUS[:file_uploaded])

        # Deliver export email
        deliver_export_email
        update_export_entry(DataExport::EXPORT_STATUS[:completed])

        # Delete local, S3 files and redis key
        delete_local_batch_folder(@out_dir)
        remove_files_from_s3
        delete_folder_from_s3(get_storage_path, S3_CONFIG[:bucket])
        BaseRedis::SpamWatcher.remove_key(get_batch_status_hash)
      ensure
        I18n.locale = I18n.default_locale
      end
    end

    def update_export_entry(export_status)
      @data_export.update(status: export_status)
    end
  end
end
