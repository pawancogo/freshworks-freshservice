# frozen_string_literal: true
module Import
  class BaseImportWorker < BaseWorker
    # Abstract worker class. Not to be used directly.
    include ImportCsvUtil
    include Itil::OthersRedis
    include Helpdesk::Utils::LocaleMethods

    CLIENT_LIST_VIEW_URL = '/a/clients/view/all'.freeze

    def perform(args)
      @import_params = args.deep_symbolize_keys
      initialize_params
      @redis_last_updated = Time.now.to_i - 60
      import
    end

    def initialize_params
      @type = @import_params[:import_type]
      @failure_records = Hash.new
      @created_records = 0
      @updated_records = 0
      @form_fields = fetch_form_fields
    end

    private

    def import_error_headers
      [
        I18n.t('imports.csv_errors.row_number'),
        I18n.t('imports.csv_errors.csv_field_name'),
        I18n.t('imports.csv_errors.form_field_name'),
        I18n.t('imports.csv_errors.value_provided'),
        I18n.t('imports.csv_errors.error')
      ]
    end

    def import
      @current_user = Account.current.users.find(@import_params[:current_user_id]).make_current
      set_locale
      map_records
      build_error_file if @failure_records.present?
      notify_via_email
    rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error "Error in #{@type}_import::#{e.message}\n#{e.backtrace.join("\n")}"
      notify_via_email(true)
    ensure
      update_redis_key
      delete_import_record
      set_others_redis_expiry(@import_params[:redis_key], 180)
      cleanup_file(@import_params[:file_info][:file_location])
      cleanup_failure_file if @failure_records.present?
    end

    def map_records
      read_file @import_params[:file_info][:file_location]
      @csv_headers = @rows.shift
      @rows.each.with_index(ROW_NUM) do |row, row_index|
        update_redis_key if Time.now.to_i - @redis_last_updated > 60
        @failed_record = false
        @row_index = row_index
        assign_field_values row
        next if @failed_record
        update_or_create_record
      end
    end

    def update_redis_key
      set_others_hash_keys(@import_params[:redis_key], [:total, @rows&.count || 0, :created, @created_records, :updated, @updated_records, :failed, @failure_records.keys.count])
      @redis_last_updated = Time.now.to_i
    end

    def assign_field_values(row)
      @params_hash = {}
      @import_params[:file_info][:fields].each { |field| @params_hash[field[0].to_sym] = row[field[1].to_i]&.strip }
      field_validations(@params_hash)
    end

    def required_fields_validation(params)
      required_fields = @form_fields.flat_map { |obj| obj.fields.select(&:required) }
      required_fields.each do |field|
        field_name = field.name.to_sym
        add_error(field_name, params[field_name], I18n.t('imports.csv_errors.required_field')) if params[field_name].blank?
      end
    end

    def add_error(field_name, value_provided, error_msg)
      @failed_record = true
      @failure_records[@row_index] ||= []
      @failure_records[@row_index].push([field_name, value_provided, error_msg])
    end

    def failed_file_name
      "failed_#{Account.current.id}_#{@import_params[:file_info][:file_name]}"
    end

    def notify_via_email(corrupted = false)
      UserNotifier.notify_import(email_params(corrupted)).deliver_custom
    end

    def email_params(corrupted = false)
      emailer_params = {
        user: @current_user,
        account: Account.current,
        type: @type,
        total: @rows&.count,
        created_count: @created_records,
        updated_count: @updated_records,
        failed_count: @failure_records.keys.count,
        imported_file_name: @import_params[:file_info][:file_name],
        client_list_view: Account.current.full_domain + CLIENT_LIST_VIEW_URL,
        service_desk_url: WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('full_domain'),
        service_desk_name: WorkspaceStrategies::Helpers::AccountCommonMethods.fetch('service_desk_name'),
      }
      if corrupted
        emailer_params[:corrupted] = true
      else
        if @failure_records.present?
          emailer_params[:file_path] = failed_file_path
          emailer_params[:file_name] = failed_file_name
        end
        emailer_params[:import_success] = true if @failure_records.empty?
      end
      emailer_params
    end

    def build_error_file
      csv_string = CSVBridge.generate do |csv|
        csv << import_error_headers
        @failure_records.each do |row_index, errors|
          errors.each do |attribute, value_provided, error|
            csv_field_index = @import_params.dig(:file_info, :fields, attribute)
            csv_field_name = @csv_headers[csv_field_index] if csv_field_index.present?
            ws_field_name = @form_fields.find { |field| field.name == attribute }&.label if attribute.present?
            csv << [row_index, csv_field_name, ws_field_name, value_provided, error]
          end
        end
      end
      write_file(csv_string)
    end

    def write_file(file_string)
      File.open(failed_file_path , 'wb') do |f|
        f.write(file_string)
      end
    end

    def failed_file_path
      @failed_file_path ||= begin
                              output_dir = Rails.root.join('tmp')
                              FileUtils.mkdir_p output_dir
                              file_path = "#{output_dir}/#{failed_file_name}"
                              file_path
                            end
    end

    def cleanup_failure_file
      return if @failed_file_path.blank?
      File.delete(@failed_file_path) if File.exist?(@failed_file_path)
    rescue => e
      Rails.logger.error "Error deleting failure file #{@failed_file_path}: #{e.message}"
    end

    def fetch_form_fields
      raise NotImplementedError
    end

    def update_or_create_record
      raise NotImplementedError
    end

    def field_validations(params)
      raise NotImplementedError
    end

    def delete_import_record
      raise NotImplementedError
    end
  end
end
