# frozen_string_literal: true
module Ticket
  class PirExporter < Export::Exporter
    def initialize(export_params)
      @no_export_data = false
      super(export_params)
    end

    def send_export_data_mail
      mail_params = {
        user: @current_user,
        domain: export_params[:host],
        url: hash_url,
        export_type: @export_type,
        start_date: (export_params[:start_date]).to_date,
        end_date: (export_params[:end_date]).to_date,
        account: @current_account,
        export_params: export_params.merge({from_email: @current_workspace.default_friendly_email}),
        pir: @current_account.post_incident_reports.find_by(display_id: export_params[:export_object_id])
      }
      DataExportMailer.pir_export(mail_params).deliver_custom
    end
  end
end
