# frozen_string_literal: true
module Export::CustomReports::ScheduleMigration::Constants
  BASE_REPORTS_URL = "#{FRESHVISUALS_CONFIG['base_url']}/api/meta/report"
  GET_SUFFIX = '?offset=%{offset}&limit=%{limit}'
  GET_REPORTS_URL = "#{BASE_REPORTS_URL}/%{report_id}/schedules#{GET_SUFFIX}"
  POST_REPORTS_URL = "#{BASE_REPORTS_URL}/%{report_id}/schedules"
  GET_WIDGETS_URL = "#{BASE_REPORTS_URL}/%{report_id}/widget/%{widget_id}/schedules#{GET_SUFFIX}"
  POST_WIDGETS_URL = "#{BASE_REPORTS_URL}/%{report_id}/widget/%{widget_id}/schedules"
  DELETE_URL = "#{FRESHVISUALS_CONFIG['base_url']}/api/meta/schedules/%{schedule_id}"
end
