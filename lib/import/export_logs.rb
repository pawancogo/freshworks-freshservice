# frozen_string_literal: true

module Import
  module ExportLogs
    def export_import_logs(export_params)
      # module_type = 'import_logs'
      return nil unless get_activities(export_params)
      file_string = csv_export
      module_name = export_params.delete(:module_name)
      return build_file(file_string, "#{module_name}_activity", 'csv')
    end

    protected

    def build_file(file_string, type, file_format = 'csv')
      output_dir = "#{Rails.root}/tmp/export/#{SecureRandom.uuid}"
      FileUtils.mkdir_p output_dir
      @file_path = "#{output_dir}/import-logs-#{Time.zone.now.strftime("%B-%d-%Y-%H:%M")}.#{file_format}"
      File.open(@file_path , 'wb') do |f|
        f.write(file_string)
      end
      @file_path
    end

    def get_activities(export_params)
      start_token = nil
      @all_activities = []
      module_name = export_params[:module_name].to_sym
      while(true) do
        activities = FreshpipeServices::BaseService.new().from_consumer(:activity_serv, module_name, {
          object_type: module_name,
          object_id: export_params[:display_id],
          account_id: Account.current.id,
          since: export_params[:since],
          before: export_params[:before],
          start_token: start_token
        })
        if activities.blank?
          Rails.logger.info "Error fetching data from hypertrail. Export-params: #{export_params}"
          return false
        end
        @all_activities += activities
        break unless activities.last.present? and (start_token = activities.last[:start_token]).present?
      end
      return true
    end

    def csv_export
      record_headers = ['Time', 'Log message']
      csv_string = CSVBridge.generate do |csv|
        csv << record_headers
        activity_data(csv)
      end
      csv_string
    end

    def activity_data(records = [])
      @records = records
      @all_activities.reverse_each do |activity| # Since latest logs present at the top
        @records << [activity[:created_at].to_datetime.utc.to_time, strip_formula_injection(RailsFullSanitizer.sanitize(activity[:content]))]
      end
    end

    def strip_formula_injection(data)
      # To avoid formula execution in Excel - Removing any preceding @,=,+,- in any field
      (data.blank? || data.is_a?(Numeric) || data.is_a?(Time)) ? data : data.to_s.gsub(/^[@=+-]*/, '')
    end
  end
end
