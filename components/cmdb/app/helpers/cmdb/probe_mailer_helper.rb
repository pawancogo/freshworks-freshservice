# frozen_string_literal: true
module Cmdb::ProbeMailerHelper
  def render_footer(report_type = '')
    options = {}
    options[:showTroubleshootMsg] = report_type.eql?('crash_report')
    options[:isUnknownError] = report_type.eql?('unknown_error_report')
    render partial: 'probe_report_footer', locals: options
  end
end
