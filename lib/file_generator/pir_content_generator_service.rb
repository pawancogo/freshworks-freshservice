# frozen_string_literal: true

module FileGenerator
  class PirContentGeneratorService < ContentGeneratorService
    include Ticket::PostIncidentReport::ContentProvider

    private

    def fetch_content
      @pir = Account.current.post_incident_reports.find_by(display_id: @args[:entity_id])
      fetch_pir_content(@pir.display_id, timeline_as_table: true)
    end

    def input_s3_file_path
      "#{pir_path}input.html"
    end

    def output_s3_file_path
      "#{pir_path}output.docx"
    end

    def pir_path
      ::Ticket::PostIncidentReport::Constants::pir_export_path(account_id: Account.current.id, workspace_id: @pir.workspace_id, ticket_id: @pir.ticket_id, id: @pir.id)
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
