# frozen_string_literal: true
module Ticket
  class TicketsBatchExportWorker
    require 'axlsx'
    include Export::Util
    include ExportCsvUtil
    include Helpdesk::Utils::LocaleMethods
    include ::Ticket::TicketField::TicketStatus
    include ::Ticket::ExportCommonMethods

    attr_accessor :export_params, :data_export, :per_page, :batch, :batch_size, :batch_pages

    DATE_TIME_PARSE = [:created_at, :due_by, :resolved_at, :updated_at, :first_response_time, :closed_at]

    PRELOAD_ASSOCIATIONS = [
      {
        flexifield: {
          flexifield_def: :flexifield_def_entries
        }
      },
      :tags,
      :ticket_body,
      :ticket_states,
      :ticket_status,
      :time_sheets,
      :requester,
      :responder,
      :department,
      :workspace
    ]

    def initialize(export_params)
      Rails.logger.info "Ticket Export Input values #{export_params} for #{Account.current.id}, #{export_params[:data_export_id]}"
      @export_params = export_params
      @data_export = Account.current.data_exports.find(export_params[:data_export_id])
      @per_page = export_params[:per_page]
      @batch = export_params[:batch]
      @batch_size = export_params[:batch_size]
      @batch_pages = export_params[:batch_pages]
      @current_account ||= Account.current
    end

    def export_tkts_data
      begin
        set_current_user(export_params[:current_user_id])
        set_locale
        update_ticket_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:started])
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
          if completed_multiple_batches?
            Rails.logger.info "completing process for Ticket Export, #{Account.current.id}, Batch size #{@batch_size}, Batch : #{@batch}, Data Export: #{export_params[:data_export_id]}"
            perform_export_completion
          end
        end
      rescue => e
        @data_export.failure!(e.message + "\n" + e.backtrace.join("\n"))
        BaseRedis::SpamWatcher.remove_key(get_batch_status_hash)
        Rails.logger.info "#{Account.current.id} Ticket Export process has been failed with error: #{e.message}"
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
        csv_headers = record_headers.collect { |header| header.ends_with?("_#{Account.current.id}") ? unescape_html(csv_hash[header]) : csv_hash[header] }
        csv << csv_headers
        ticket_data(csv, record_headers)
      end
      csv_string
    end

    def xlsx_export
      @xls_hash = export_params[:export_fields]
      @headers = export_params[:skip_fields_check] ? export_params[:export_fields].keys.sort : delete_invisible_fields
      @records = ticket_data(@headers)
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

    def ticket_data(records = [], headers)
      @records = records
      @batch_pages.times do
        add_to_records(headers, fetch_es_ticket_data)
        export_params[:page] += 1
      end
      @records
    end

    def add_to_records(headers, items)
      @records ||= []
      # Temporary workaround for '.' in values
      # Need to check and remove with better fix after Rails 3 migration
      ActiveRecord::Associations::Preloader.new(records: Array(items), associations: column_specific_associations(headers)).call
      preloaded_skills = preload_skills_for_headers(items) if preload_skills?(headers)
      items.each do |item|
        record = []
        headers.each do |val|
          data = get_export_field_data(item, val, preloaded_skills)
          data = export_datetime_format(data) if (DATE_TIME_PARSE.include?(val.to_sym) || "custom_date".eql?(allowed_fields[val])) and data.present?
          record << escape_html(strip_formula_injection(data))
        end
        @records << record
      end
    end

    def column_specific_associations(headers)
      headers.include?('approval_status_name') ? [:itil_ticket].concat(PRELOAD_ASSOCIATIONS) : PRELOAD_ASSOCIATIONS
    end

    def preload_skills?(headers)
      headers.include?('skill_name') && @current_account.agent_skills_configured?
    end

    def preload_skills_for_headers(items)
      return {} unless items.any?
      skill_ids = items.filter_map(&:skill_id).uniq
      skills = ::SkillCore::Services::PublicInterface.load_skills(skill_ids)
      skills.index_by { |skill| skill[:id] }
    end

    def get_skill_name(ticket, preloaded_skills)
      return nil if ticket.skill_id.blank?
      preloaded_skills[ticket.skill_id]&.dig(:name)
    end

    def get_export_field_data(item, field_name, preloaded_skills)
      if field_name.eql?('skill_name')
        get_skill_name(item, preloaded_skills)
      elsif field_name.eql?('resolution_time_bhrs') && ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.exclude?(item.status)
        nil
      else
        item.field_value(field_name, :value_as_str)
      end
    end

    def allowed_fields
      # once migrated to ember export_params[:skip_fields_check] can be removed
      @allowed_fields ||= begin
        Hash[*(export_fields.collect do |key|
          [key[:value], key[:type]].concat( nested_fields_values(key) )
        end).flatten]
      end
    end

    def nested_fields_values(key)
      return [] unless key[:type] == 'nested_field'
      key[:levels].collect { |lvl| [lvl[:name], nil ] }
    end

    def fetch_es_ticket_data
      es_filter_obj = Filter::TicketEsFilter.new(export_params)
      es_filter_obj.filter(export_params[:advanced_data_hash].present?)
    end

    def build_batch_file(file_string, file_format = 'csv')
      file_format = file_format.eql?('xls') ? 'xlsx' : file_format
      file_name = "Tickets_#{@batch}.#{file_format}"
      @out_dir ||= "#{Rails.root}/tmp/#{Account.current.id}/ticket_export/#{@data_export.id}"
      FileUtils.mkdir_p(@out_dir) unless File.exist?(@out_dir)
      file_path = File.join(@out_dir, file_name)
      if file_format.eql?("xlsx")
        file_string.serialize(file_path)
      elsif file_format.eql?('csv')
        write_csv_file(file_string, file_path)
      else
        write_file(file_string, file_path)
      end
      upload_in_s3(file_path, "#{Account.current.id}/ticket_export/#{@data_export.id}/#{file_path.split('/').last}")
    end

    def single_batch?
      @batch_size == 1
    end

    def get_batch_status_hash
      @data_export.ticket_export_batch_status_hash
    end

    def completed_multiple_batches?
      # Rails.logger.info "completed_multiple_batches : #{@batch_size},export_check_status: #{all_batch_complete?} "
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
      update_ticket_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:file_uploaded])
      deliver_export_email
      update_ticket_export_batch_status(@batch, DataExport::TICKET_BATCH_EXPORT_STATUS[:completed])
      BaseRedis::SpamWatcher.remove_key(get_batch_status_hash)
    end

    def build_exp_file(file_string)
      build_file(file_string, 'ticket', export_params[:format])
    end

    def perform_export_completion
      begin
        Rails.logger.info "Tickets perform_export_completion acc: #{Account.current.id}, data_export_id: #{export_params[:data_export_id]}"
        get_files_from_s3
        zip_all_files zip_file_path
        # Rails.logger.info " After zipping files #{Account.current.id}"
        update_export_entry(DataExport::EXPORT_STATUS[:file_created])
        upload_attachment
        update_export_entry(DataExport::EXPORT_STATUS[:file_uploaded])
        deliver_export_email
        # Rails.logger.info " After delivering exported files #{Account.current.id}"
        update_export_entry(DataExport::EXPORT_STATUS[:completed])
        delete_files_from_s3
        BaseRedis::SpamWatcher.remove_key(get_batch_status_hash)
      ensure
        I18n.locale = I18n.default_locale
      end
    end

    def get_files_from_s3
      BaseRedis::SpamWatcher.get_full_hash(get_batch_status_hash).each do |key, _val|
        begin
          # Rails.logger.info " File Transfer files from S3 for Key:#{key}, Val:#{val}"
          batch_no = key.split('_').last
          file_format = export_params[:format].eql?('xls') ? 'xlsx' : export_params[:format]
          source_data = CloudAdapter::Storage.get_bucket(S3_CONFIG[:bucket], {region: S3_CONFIG[:region]})
          source_data = source_data.object(load_source_key(batch_no, file_format))
          destination_path = load_destination_file_path(batch_no, file_format)
          FileUtils.mkdir_p(@out_dir) unless File.exist?(@out_dir)
          source_data.get(response_target: destination_path)
        rescue => e
          Rails.logger.info "Error in file download #{e}"
        end
      end
    end

    def load_source_key(batch_no, file_format)
      "#{Account.current.id}/ticket_export/#{@data_export.id}/Tickets_#{batch_no}.#{file_format}"
    end

    def load_destination_file_path(batch_no, file_format)
      "#{Rails.root}/tmp/#{Account.current.id}/ticket_export/#{@data_export.id}/Tickets_#{batch_no}.#{file_format}"
    end

    def zip_all_files(zip_file_path)
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        file_list = Dir.glob(@out_dir + '/*')
        file_list.each do |file|
          file_name = File.basename(file)
          zipfile.add(file_name, file)
        end
      end
    end

    def zip_file_path
      File.join(@out_dir, 'Tickets_Export.zip')
    end

    def update_export_entry(export_status)
      @data_export.update(status: export_status)
    end

    def upload_attachment
      att = Account.current.attachments.new(attachment_attributes(zip_file_path))
      att.skip_file_type_validation = true
      att.save!
      s3_path = Helpdesk::Attachment.s3_path(att.id, att.content_file_name)
      CloudAdapter::Storage.store(s3_path, File.read(zip_file_path), S3_CONFIG[:bucket], {:acl => 'private', 'content_type' => att.content_content_type })
    end

    def attachment_attributes(zip_file_path)
      filename = zip_file_path.split('/').last
      { content_file_name: filename,
        content_content_type: 'application/octet-stream',
        content_file_size:  File.size(zip_file_path),
        attachable_id: @data_export.id,
        description: 'ticket_export_data',
        attachable_type: 'DataExport'
      }
    end

    def deliver_export_email
      DataExportMailer.ticket_export({
        user: User.current,
        domain: export_params[:portal_url],
        url: hash_url(export_params[:portal_url]),
        export_params: export_params,
        portal_name: export_params[:portal_name]
      }).deliver_custom
    end

    def delete_files_from_s3
    end
  end
end
