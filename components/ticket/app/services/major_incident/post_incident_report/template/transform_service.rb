# frozen_string_literal: true

module MajorIncident
  module PostIncidentReport
    module Template
      class TransformService < FileGenerator::ContentGeneratorService
        def call
          generate_content
          process_response
        end

        private

        attr_reader :args

        def generate_content
          begin
            convert_to_required_format
          rescue => e
            Rails.logger.error("Error while generating file content using lambda: #{@args.inspect}")
            NewRelic::Agent.notice_error(e)
          end
        ensure
          delete_generated_files
        end

        def process_response
          response = JSON.parse(@parsed_response['fileBytes'])
          if response['success']
            message = { status: :ok, success: true, message: output_s3_file_path }
          else
            message = { status: :bad_request, success: false, message: response['errors'].to_sym }
          end
          Rts::Sender.new(context: { "channel_name": args[:attachment][:channel_name], "ti": args[:attachment][:ti], "context_type": args[:context_type] }, message: message).call
        end

        def input_s3_file
          current_account.attachments.find_by(id: args[:attachment][:id])
        end

        def input_s3_file_path
          input_s3_file.content.path
        end

        def output_s3_file_path
          "#{template_path}output.html"
        end

        def template_path
          ::Ticket::PostIncidentReport::Constants::post_incident_report_template_path(account_id: Account.current.id, template_id: args[:attachment][:id], workspace_id: args[:workspace_id])
        end

        def s3_bucket_name
          # using cdn bucket to store pir i/p and o/p content
          S3_CONFIG[:bucket]
        end

        def convert_to_format
          'html'
        end

        def convert_from_format
          'docx'
        end

        # output file deletion is skipped as it is used in controller
        # output file will be deleted via bucket policy
        def delete_generated_files
          input_s3_file.destroy
        end
      end
    end
  end
end
