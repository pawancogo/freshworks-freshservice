# frozen_string_literal: true

class Itil::ExportDepartments < BaseWorker
  include ExportCsvUtil
  include Rails.application.routes.url_helpers
  include ::Export::Util
  include Itil::DepartmentsHelper

  sidekiq_options queue: :itilExportQueue

  def perform(args)
    begin
      @csv_hash = args[:csv_hash]
      @portal_url = args[:portal_url]
      @msp_dept_title = args[:msp_title]
      @data_hash = args[:data_hash] || []
      set_current_user(args)
      I18n.locale = (User.current and User.current.language) ? User.current.language : Account.current.language
      export_data
    ensure
      User.reset_current_user
      I18n.locale = I18n.default_locale
    end
  end

  private

  def export_data
    csv_string = CSVBridge.generate do |csv|
      csv << @csv_hash.keys
      map_csv(csv)
    end
    check_and_create_export(:department)
    build_file(csv_string, 'department'.freeze)
    mail_to_user
  end

  def map_csv(csv)
    # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
    # rubocop disable comment only to except flexifield_0
    query = Account.current.departments.includes(:flexifield_0, :department_domains)
    # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
    query = ExportHelper.update_query_for_workspace_scope(query, @data_hash, :workspace)
    query.find_each(batch_size: 500) do |department|
      department_json = arrange_data(department)
      csv_data = []
      @csv_hash.each do |_key, val|
        data = strip_formula_injection( department_json[val] )
        csv_data << escape_html(data)
      end
      csv << csv_data if csv_data.any?
    end
  end

  def arrange_data(dept)
    dept_json = dept.as_json
    dept_json = dept_json['itil_department'].merge(dept_json['itil_department']['custom_field'])
    dept_json['head_id'] = dept.head_email if dept_json.key?('head_id')
    dept_json['prime_user_id'] = dept.prime_user_email  if dept_json.key?('prime_user_id')
    dept_json['workspace_name'] = dept.workspace.name if @csv_hash.value?('workspace_name')
    dept_json
  end

  def mail_to_user
    DataExportMailer.department_export({
                                    user: User.current,
                                    domain: @portal_url,
                                    url: hash_url(@portal_url),
                                    msp_dept_title: @msp_dept_title
                                  }).deliver_custom
  end
end
