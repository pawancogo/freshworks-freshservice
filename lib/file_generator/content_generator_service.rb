# frozen_string_literal: true

module FileGenerator
  class ContentGeneratorService < ApplicationService
    def initialize(args)
      @args = args
    end

    def call
      generate_content
    end

    private

    def generate_content
      begin
        # @args[:skip_input_generation] can be set to true if file is already present in s3.
        store_input_content_to_s3(fetch_content, input_s3_file_path) unless @args[:skip_input_generation]
        convert_to_required_format
        read_output_content_from_s3(output_s3_file_path)
      rescue => e
        Rails.logger.error("Error while generating file content using file converter service: convert_from_format=#{@args[:convert_from_format]} convert_to_format=#{@args[:convert_to_format]} #{e.message}")
        NewRelic::Agent.notice_error(e)
      end
    ensure
      delete_generated_files
    end

    def delete_generated_files
      file_paths_to_delete = [ output_s3_file_path ]
      file_paths_to_delete << input_s3_file_path unless @args[:skip_input_generation]
      file_paths_to_delete.each do |s3_file_path|
        delete_file_from_s3(s3_file_path)
      end
    end

    def fetch_content
      raise NotImplementedError, "Subclasses must implement fetch_content method"
    end

    def store_input_content_to_s3(content, input_s3_file_path)
      CloudAdapter::Storage.store(input_s3_file_path, content, s3_bucket_name)
    rescue => e
      Rails.logger.error("Error occurred while storing input file to s3: #{e.message}")
      raise e
    end

    def convert_to_required_format
      if Account.current.itom_fcs? && fcs_cloud_enabled?
        if multipart_strategy?
          convert_with_file_converter_service
        else
          presigned_convert_and_update
        end
      else
        invoke_lambda
      end
    end

    def fcs_cloud_enabled?
      BaseRedis.get_key(Redis::RedisKeys::ASPOSE_ITOM_CLOUD_ENABLED).to_s.eql?('true')
    end

    def multipart_strategy?
      endpoint = FileConverter::Constants::FCS_CONFIG[:endpoint].to_s
      Rails.env.development? && endpoint.present? && endpoint.include?(FileConverter::Constants::FCS_MULTIPART_ENDPOINT_SUBSTRING)
    end

    def convert_with_file_converter_service
      conversion_start_time = Time.zone.now
      result = nil
      strategy = 'multipart (tempfile)'

      input_tempfile do |tmp|
        log_fcs_conversion_start(strategy)

        result = call_file_converter_service(
          strategy: strategy,
          file_path: tmp.path
        )
      end

      raise FileConversionError, FileConverter::Constants::MSG_FILE_CONVERSION_FAILED unless result&.dig(:success)
      converted_content = result[:data]
      raise FileConversionError, 'File Converter did not return converted content' if converted_content.blank?

      # Store converted content to S3 to maintain backward compatibility
      store_output_content_to_s3(converted_content.force_encoding('BINARY'), output_s3_file_path)

      # Set @parsed_response in Lambda format for backward compatibility with TransformService
      @parsed_response = { 'fileBytes' => { success: true }.to_json }

      log_fcs_conversion_complete(strategy, conversion_start_time)
      result
    end

    def presigned_convert_and_update
      conversion_start_time = Time.zone.now
      file_url = generate_input_presigned_url
      output_upload_url = generate_output_presigned_upload_url
      output_file_name = File.basename(output_s3_file_path)
      strategy = 'presigned URLs'

      log_fcs_conversion_start(strategy)

      result = call_file_converter_service(
        strategy: strategy,
        file_url: file_url,
        presigned_upload_url: output_upload_url,
        output_file_name: output_file_name
      )

      raise FileConversionError, FileConverter::Constants::MSG_FILE_CONVERSION_FAILED unless result&.dig(:success)
      output_file_size = result.dig(:data, :file_size)
      raise FileConversionError, 'File Converter did not return file size' if output_file_size.blank?

      # Set @parsed_response in Lambda format for backward compatibility with TransformService
      @parsed_response = { 'fileBytes' => { success: true }.to_json }

      log_fcs_conversion_complete(strategy, conversion_start_time)
      result
    end

    def call_file_converter_service(strategy:, file_path: nil, file_url: nil, presigned_upload_url: nil, output_file_name: nil)
      start_time = Time.zone.now
      log_fcs_request_headers(strategy, input_file_url: file_url)

      service_params = {
        action: :convert,
        from_format: convert_from_format,
        to_format: convert_to_format
      }
      service_params[:file_path] = file_path if file_path
      service_params[:file_url] = file_url if file_url
      service_params[:presigned_upload_url] = presigned_upload_url if presigned_upload_url
      service_params[:output_file_name] = output_file_name if output_file_name

      result = FileConverter::Service.new(**service_params).call

      log_fcs_response(result, start_time, strategy)
      raise FileConversionError, FileConverter::Constants::MSG_FILE_CONVERSION_FAILED unless result&.dig(:success)

      result
    end

    def generate_input_presigned_url
      options = { expires_in: 600, secure: true, region: S3_CONFIG[:region] }
      CloudWrapper::Storage.presigned_url('aws', input_s3_file_path, s3_bucket_name, options)
    end

    def generate_output_presigned_upload_url
      content_type = mime_type_for_format(convert_to_format)
      options = { expires_in: 600, secure: true, action: :put, content_type: content_type, region: S3_CONFIG[:region] }
      CloudAdapter::Storage.url_for(output_s3_file_path, s3_bucket_name, options)
    end

    def mime_type_for_format(format)
      case format.to_s.downcase
      when 'docx' then 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
      when 'html' then 'text/html'
      else
        raise ArgumentError, "Unsupported format: #{format}. Only 'docx' and 'html' are supported."
      end
    end

    def input_tempfile
      raise ArgumentError, 'block required' unless block_given?
      file_extension = ".#{convert_from_format}"
      Tempfile.create([File.basename(input_s3_file_path, '.*'), file_extension]) do |tf|
        tf.binmode
        CloudAdapter::Storage.download_object_to_disk(input_s3_file_path, s3_bucket_name, tf.path)
        tf.flush
        yield tf
      end
    end

    def store_output_content_to_s3(content, output_s3_file_path)
      CloudAdapter::Storage.store(output_s3_file_path, content, s3_bucket_name)
    rescue => e
      Rails.logger.error("Error occurred while storing output file to s3: #{e.message}")
      raise e
    end

    def read_output_content_from_s3(output_s3_file_path)
      CloudAdapter::Storage.read(output_s3_file_path, s3_bucket_name)
    rescue => e
      Rails.logger.error("Error occurred while reading input file from s3: #{e.message}")
      raise e
    end

    def delete_file_from_s3(s3_file_path)
      CloudAdapter::Storage.delete(s3_file_path, s3_bucket_name)
    rescue => e
      Rails.logger.error("Error occurred while deleting output file from s3: #{e.message}")
    end

    def input_s3_file_path
      raise NotImplementedError, "Subclasses must implement this method"
    end

    def output_s3_file_path
      raise NotImplementedError, "Subclasses must implement this method"
    end

    def s3_bucket_name
      raise NotImplementedError, "Subclasses must implement this method"
    end

    def convert_to_format
      raise NotImplementedError, "Subclasses must implement this method"
    end

    def convert_from_format
      raise NotImplementedError, "Subclasses must implement this method"
    end

    def invoke_lambda
      newrelic_begin_rescue do
        response = CloudAdapter::Lambda.invoke({payload: lambda_payload.to_json, function_name: LAMBDA_CONFIG[:functions]['file_converter'], invocation_type: 'RequestResponse'}, {region: PodConfig['CURRENT_REGION']})
        @parsed_response = JSON.parse(response.payload.string)
        Rails.logger.info("Completed Document Convertion, status_code:: #{response.status_code}, msg:: #{@parsed_response}")
      end
    end

    def lambda_payload
      {
        convertTo: convert_to_format,
        convertFrom: convert_from_format,
        bucketName: s3_bucket_name,
        s3Region: S3_CONFIG[:region],
        inputFilePath: input_s3_file_path,
        outputFilePath: output_s3_file_path,
        asposePubKey: ASPOSE_CONFIG[:public_key].to_s,
        asposePrivateKey: ASPOSE_CONFIG[:private_key].to_s
      }
    end

    def log_fcs_request_headers(strategy, input_file_url: nil)
      Rails.logger.info("FCS Request: strategy=#{strategy} " \
                       "account_id=#{Account.current&.id} " \
                       "from_format=#{convert_from_format} to_format=#{convert_to_format} " \
                       "input_method=#{input_file_url.present? ? 'presigned_url' : 'tempfile'}")
    end

    def log_fcs_response(result, start_time, strategy)
      duration = Time.zone.now - start_time
      status = result&.dig(:success) ? 'success' : 'failure'
      error_code = result&.dig(:error, :error_code)

      Rails.logger.info("FCS Response: strategy=#{strategy} status=#{status} " \
                       "account_id=#{Account.current&.id} " \
                       "response_code=#{result&.dig(:success) ? '200' : 'error'} " \
                       "error_code=#{error_code} " \
                       "duration=#{duration.round(3)}s")
    end

    def log_fcs_conversion_start(strategy)
      Rails.logger.info("FCS Conversion Start: strategy=#{strategy} " \
                       "account_id=#{Account.current&.id} " \
                       "from_format=#{convert_from_format} to_format=#{convert_to_format}")
    end

    def log_fcs_conversion_complete(strategy, start_time)
      total_duration = Time.zone.now - start_time
      Rails.logger.info("FCS Conversion Complete: strategy=#{strategy} " \
                       "account_id=#{Account.current&.id} " \
                       "from_format=#{convert_from_format} to_format=#{convert_to_format} " \
                       "total_duration=#{total_duration.round(3)}s")
    end
  end
end
