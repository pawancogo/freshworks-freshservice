# frozen_string_literal: true
module FileConverter
  class Service < ::ApplicationService
    include FileConverter::Constants

    def initialize(action:, from_format:, to_format:, file_path: nil, file_url: nil, presigned_upload_url: nil, output_file_name: nil)
      raise ArgumentError, 'Invalid action' unless ENDPOINTS.key?(action)
      raise ArgumentError, 'Provide either file_path or file_url, not both' if file_path && file_url
      raise ArgumentError, 'file_path or file_url must be present' if file_path.nil? && file_url.nil?

      @action = action
      @from_format = from_format
      @to_format = to_format
      @file_path = file_path
      @file_url = file_url
      @presigned_upload_url = presigned_upload_url
      @output_file_name = output_file_name
    end

    def call
      response = send(@action)
      handle_response(response)
    end

    private

    def convert
      proxy = FcsProxy.new(
        url: ENDPOINTS[@action],
        request_method: 'POST',
        from_format: @from_format,
        to_format: @to_format,
        file_path: @file_path,
        file_url: @file_url,
        presigned_upload_url: @presigned_upload_url,
        output_file_name: @output_file_name
      )
      proxy.perform_request
    end

    def self.jwt_token
      FcsProxy.new(
        url: ENDPOINTS[:convert],
        request_method: 'POST',
        from_format: 'docx',
        to_format: 'pdf',
        file_path: '/tmp/abc.docx',
        file_url: nil
      ).send(:jwt_token)
    end

    def handle_response(response)
      if response.success?
        {
          success: true,
          data: parsed_body(response)
        }
      else
        log_failure(response)
        error_body = parsed_body(response) rescue {}
        {
          success: false,
          error: {
            code: 'service_unavailable',
            message: 'The file conversion service is currently unavailable.',
            details: response.body,
            error_code: error_body['error_code']
          }
        }
      end
    end

    def parsed_body(response)
      json_response?(response) ? JSON.parse(response.body).with_indifferent_access : response.body
    end

    def json_response?(response)
      ct = response.headers['Content-Type'] || response.headers['content-type']
      ct&.downcase&.include?('application/json')
    end

    def log_failure(response)
      Rails.logger.tagged('FCS-PLATFORM-ERROR') do
        Rails.logger.info("acc=#{Account.current.id} body=#{response.body}")
      end
    end
  end
end
