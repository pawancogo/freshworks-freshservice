# frozen_string_literal: true

module PostIncidentReport
  class TemplateExporter < Export::Exporter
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
        account: @current_account,
        export_params: export_params.merge({from_email: @current_workspace.default_friendly_email}),
        template: @current_account.post_incident_report_templates.find_by(id: export_params[:export_object_id])
      }
      DataExportMailer.pir_template_export(mail_params).deliver_custom
    end
  end
end
