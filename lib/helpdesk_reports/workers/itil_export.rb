class HelpdeskReports::Workers::ItilExport
  extend Resque::AroundPerform

  @queue = "itil_custom_report_export_queue"

  def self.perform(params)
    raise StandardError.new("Unsupported format (#{params[:format]}) in HelpdeskReports::Workers::ItilExport") unless Itil::CustomReports::Constants::ReportConstants::EXPORTER.has_key?(params[:format])
    # current_account is set in Resque::AroundPerform
    Account.current.users.find(params[:current_user_id]).make_current
    c_report = Account.current.custom_reports.find(params[:id])
    c_report.export(params)
  end

end