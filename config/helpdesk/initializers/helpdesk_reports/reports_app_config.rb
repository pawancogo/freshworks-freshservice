module ReportsAppConfig
  config = YAML::load_file(File.join(Rails.root, 'config/enterprise_reports', 'reports_app.yml'))[Rails.env]
  HOST = "#{config['host']}"
  PORT = "#{config['port']}"

  TICKET_REPORTS_URL = "#{HOST}#{PORT}#{config['ticket_reports']}"
  TIMESHEET_REPORTS_URL = ""
  
  # BUCKET_QUERY = YAML::load_file(File.join(Rails.root, 'config/enterprise_reports', 'bucket_query.yml'))

  #Reports constraints for specific report_type/subscription_plan combination
  REPORT_CONSTRAINTS = YAML::load_file(File.join(Rails.root, 'config/helpdesk_reports', 'reports_constraints.yml'))
  ITIL_REPORT_CONSTRAINTS = YAML::load_file(File.join(Rails.root, 'config/enterprise_reports', 'itil_reports_constraints.yml'))
  
  ITIL_CUSTOM_REPORTS_URL = "http://#{HOST}:#{PORT}/itil/enterprise_reports/execute/"
  ITIL_REPORT_EXEC_QUERY_URL = "http://#{HOST}:#{PORT}/itil/enterprise_reports/execute_dml/"

  # TODO: LegacyReport: Cleanup
  FACTORY_REPORTS_DATA_SYNC_PROGRESS_URI = "http://#{HOST}:#{PORT}/itil/factory_reports/get_freports_data_sync_progres"
  FACTORY_REPORTS_DATA_SYNC_API_URI = "http://#{HOST}:#{PORT}/itil/factory_reports/initiate_freports_data_sync"
  # TODO: LegacyReport: Cleanup
end
