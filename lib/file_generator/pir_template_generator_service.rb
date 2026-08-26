# frozen_string_literal: true

module FileGenerator
  class PirTemplateGeneratorService < ContentGeneratorService
    include Ticket::PostIncidentReport::TemplateProvider

    private

    def fetch_content
      fetch_pir_template_content(pir_template.id, timeline_as_table: pir_template.name.eql?(Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME))
    end

    def pir_template
      Account.current.post_incident_report_templates.find_by(id: @args[:entity_id])
    end

    def input_s3_file_path
      "#{pir_template_path}input.html"
    end

    def output_s3_file_path
      "#{pir_template_path}output.docx"
    end

    def pir_template_path
      ::Ticket::PostIncidentReport::Constants::pir_template_export_path(account_id: Account.current.id, template_id: pir_template.id, workspace_id: pir_template.workspace_id)
    end

    def s3_bucket_name
      # using cdn bucket to store pir i/p and o/p content
      S3_CONFIG[:bucket]
    end

    def convert_to_format
      'docx'
    end

    def convert_from_format
      'html'
    end
  end
end
