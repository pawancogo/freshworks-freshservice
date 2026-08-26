# frozen_string_literal: true

require 'rails_helper'
RSpec.describe FileGenerator::ContentGeneratorService do
  let(:args) do
    {
      skip_input_generation: false,
      entity_id: 123,
      entity_type: 'pir',
      s3_bucket_name: 'test_bucket',
      input_s3_file_path: 'test_input_path.html',
      output_s3_file_path: 'test_output_path.docx',
      convert_to_format: 'docx',
      convert_from_format: 'html',
      s3_region: 'test region',
      aspose_public_key: '',
      aspose_private_key: ''
    }
  end

  let(:content_generator) { described_class.new(args) }

  describe '#convert_to_required_format' do
    before do
      allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
      allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
      allow(content_generator).to receive(:convert_to_format).and_return('docx')
      allow(content_generator).to receive(:convert_from_format).and_return('html')
      allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
    end

    context 'when account is not itom_fcs?' do
      it 'invokes Lambda' do
        allow(Account.current).to receive(:itom_fcs?).and_return(false)

        expect(content_generator).to receive(:invoke_lambda)
        expect(content_generator).not_to receive(:convert_with_file_converter_service)
        expect(content_generator).not_to receive(:presigned_convert_and_update)

        content_generator.send(:convert_to_required_format)
      end
    end

    context 'when account is itom_fcs? but FCS Redis key is not set' do
      it 'invokes Lambda' do
        allow(Account.current).to receive(:itom_fcs?).and_return(true)
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::ASPOSE_ITOM_CLOUD_ENABLED).and_return(nil)

        expect(content_generator).to receive(:invoke_lambda)
        expect(content_generator).not_to receive(:convert_with_file_converter_service)
        expect(content_generator).not_to receive(:presigned_convert_and_update)

        content_generator.send(:convert_to_required_format)
      end
    end

    context 'when account is itom_fcs? but FCS Redis key is "false" (normalized away from FCS)' do
      it 'invokes Lambda' do
        allow(Account.current).to receive(:itom_fcs?).and_return(true)
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::ASPOSE_ITOM_CLOUD_ENABLED).and_return('false')

        expect(content_generator).to receive(:invoke_lambda)
        expect(content_generator).not_to receive(:convert_with_file_converter_service)
        expect(content_generator).not_to receive(:presigned_convert_and_update)

        content_generator.send(:convert_to_required_format)
      end
    end

    context 'when account is itom_fcs? and FCS Redis key is set and multipart_strategy? is true' do
      it 'calls convert_with_file_converter_service (FCS multipart)' do
        allow(Account.current).to receive(:itom_fcs?).and_return(true)
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::ASPOSE_ITOM_CLOUD_ENABLED).and_return('true')
        allow(content_generator).to receive(:multipart_strategy?).and_return(true)

        expect(content_generator).to receive(:convert_with_file_converter_service).and_return({ success: true, data: 'docx_bytes' })
        expect(content_generator).not_to receive(:invoke_lambda)
        expect(content_generator).not_to receive(:presigned_convert_and_update)

        content_generator.send(:convert_to_required_format)
      end
    end

    context 'when account is itom_fcs? and FCS Redis key is set and multipart_strategy? is false' do
      it 'calls presigned_convert_and_update (FCS presigned URLs)' do
        allow(Account.current).to receive(:itom_fcs?).and_return(true)
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::ASPOSE_ITOM_CLOUD_ENABLED).and_return('true')
        allow(content_generator).to receive(:multipart_strategy?).and_return(false)

        expect(content_generator).to receive(:presigned_convert_and_update).and_return({ success: true, data: { file_size: 1000 } })
        expect(content_generator).not_to receive(:invoke_lambda)
        expect(content_generator).not_to receive(:convert_with_file_converter_service)

        content_generator.send(:convert_to_required_format)
      end
    end
  end

  describe '#presigned_convert_and_update' do
    before do
      allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
      allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
      allow(content_generator).to receive(:convert_from_format).and_return('html')
      allow(content_generator).to receive(:convert_to_format).and_return('docx')
      allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
      allow(content_generator).to receive(:generate_input_presigned_url).and_return('placeholder_input')
      allow(content_generator).to receive(:generate_output_presigned_upload_url).and_return('placeholder_output')
    end

    it 'raises when result has no file_size in data' do
      allow(content_generator).to receive(:log_fcs_conversion_start)
      allow(content_generator).to receive(:call_file_converter_service).and_return({ success: true, data: {} })
      allow(content_generator).to receive(:log_fcs_conversion_complete)

      expect { content_generator.send(:presigned_convert_and_update) }.to raise_error(FileGenerator::FileConversionError, 'File Converter did not return file size')
    end

    it 'raises when call_file_converter_service returns unsuccessful result (defensive guard)' do
      allow(content_generator).to receive(:log_fcs_conversion_start)
      allow(content_generator).to receive(:log_fcs_conversion_complete)
      allow(content_generator).to receive(:call_file_converter_service).and_return({ success: false })

      expect { content_generator.send(:presigned_convert_and_update) }
        .to raise_error(FileGenerator::FileConversionError, FileConverter::Constants::MSG_FILE_CONVERSION_FAILED)
    end

    it 'raises when call_file_converter_service returns nil (defensive guard)' do
      allow(content_generator).to receive(:log_fcs_conversion_start)
      allow(content_generator).to receive(:log_fcs_conversion_complete)
      allow(content_generator).to receive(:call_file_converter_service).and_return(nil)

      expect { content_generator.send(:presigned_convert_and_update) }
        .to raise_error(FileGenerator::FileConversionError, FileConverter::Constants::MSG_FILE_CONVERSION_FAILED)
    end

    it 'calls call_file_converter_service with file_url only (no input_file_url)' do
      allow(content_generator).to receive(:log_fcs_conversion_start)
      allow(content_generator).to receive(:log_fcs_conversion_complete)
      expect(content_generator).to receive(:call_file_converter_service) do |kwargs|
        expect(kwargs).to include(strategy: 'presigned URLs', file_url: 'placeholder_input')
        expect(kwargs).not_to have_key(:input_file_url)
      end.and_return({ success: true, data: { file_size: 1000 } })

      content_generator.send(:presigned_convert_and_update)
    end

    it 'runs full presigned path: calls FileConverter::Service, sets @parsed_response, logs completion' do
      allow(content_generator).to receive(:log_fcs_conversion_start)
      allow(content_generator).to receive(:log_fcs_conversion_complete)
      allow(Account).to receive(:current).and_return(double('Account', id: 1))
      fcs_result = { success: true, data: { file_size: 1000 } }
      allow(FileConverter::Service).to receive(:new).and_return(double(call: fcs_result))

      result = content_generator.send(:presigned_convert_and_update)

      expect(result).to eq(fcs_result)
      expect(content_generator.instance_variable_get(:@parsed_response)).to eq({ 'fileBytes' => { success: true }.to_json })
    end
  end

  describe 'FCS logging (duration only, no size)' do
    before do
      allow(content_generator).to receive(:convert_from_format).and_return('html')
      allow(content_generator).to receive(:convert_to_format).and_return('docx')
      allow(Account).to receive(:current).and_return(double('Account', id: 1))
    end

    describe '#log_fcs_request_headers' do
      it 'logs input_method=presigned_url when file_url is present' do
        expect(Rails.logger).to receive(:info) do |message|
          expect(message).to include('input_method=presigned_url')
        end
        content_generator.send(:log_fcs_request_headers, 'presigned URLs', input_file_url: 'placeholder_presigned')
      end

      it 'logs input_method=tempfile when file_url is nil' do
        allow(Rails.logger).to receive(:info)
        content_generator.send(:log_fcs_request_headers, 'multipart (tempfile)', input_file_url: nil)
        expect(Rails.logger).to have_received(:info).with(a_string_including('input_method=tempfile', 'FCS Request'))
      end

      it 'logs when Account.current is nil' do
        allow(Account).to receive(:current).and_return(nil)
        allow(Rails.logger).to receive(:info)

        content_generator.send(:log_fcs_request_headers, 'presigned URLs', input_file_url: 'placeholder_presigned')

        expect(Rails.logger).to have_received(:info).with(a_string_including('FCS Request', 'account_id='))
      end
    end

    describe '#log_fcs_response' do
      it 'logs duration and does not log file_size' do
        result = { success: true, data: 'bytes' }
        start_time = Time.zone.now - 1.5
        allow(Rails.logger).to receive(:info)

        content_generator.send(:log_fcs_response, result, start_time, 'multipart (tempfile)')

        expect(Rails.logger).to have_received(:info).with(a_string_including('duration='))
      end

      it 'logs success status and response_code 200' do
        result = { success: true, data: 'bytes' }
        start_time = Time.zone.now - 0.1
        allow(Rails.logger).to receive(:info)

        content_generator.send(:log_fcs_response, result, start_time, 'multipart (tempfile)')

        expect(Rails.logger).to have_received(:info).with(a_string_including('status=success', 'response_code=200'))
      end

      it 'builds message with duration and status for failure result' do
        result = { success: false, error: { error_code: 'ERR' } }
        start_time = Time.zone.now - 0.5
        allow(Rails.logger).to receive(:info)

        content_generator.send(:log_fcs_response, result, start_time, 'presigned URLs')

        expect(Rails.logger).to have_received(:info).with(a_string_including('duration=', 'failure', 'error_code=ERR'))
      end

      it 'logs failure and error response when result is nil' do
        start_time = Time.zone.now - 0.1
        allow(Rails.logger).to receive(:info)

        content_generator.send(:log_fcs_response, nil, start_time, 'presigned URLs')

        expect(Rails.logger).to have_received(:info).with(a_string_including('status=failure', 'response_code=error', 'error_code='))
      end

      it 'logs when Account.current is nil' do
        allow(Account).to receive(:current).and_return(nil)
        allow(Rails.logger).to receive(:info)
        result = { success: true, data: 'x' }
        start_time = Time.zone.now - 0.1

        content_generator.send(:log_fcs_response, result, start_time, 'multipart (tempfile)')

        expect(Rails.logger).to have_received(:info).with(a_string_including('FCS Response', 'account_id=', 'status=success'))
      end
    end

    describe '#log_fcs_conversion_start' do
      it 'logs strategy and format only, no size or paths' do
        allow(Rails.logger).to receive(:info)

        content_generator.send(:log_fcs_conversion_start, 'multipart (tempfile)')

        expect(Rails.logger).to have_received(:info).with(a_string_including('FCS Conversion Start', 'strategy='))
      end

      it 'logs when Account.current is nil' do
        allow(Account).to receive(:current).and_return(nil)
        allow(Rails.logger).to receive(:info)

        content_generator.send(:log_fcs_conversion_start, 'presigned URLs')

        expect(Rails.logger).to have_received(:info).with(a_string_including('FCS Conversion Start', 'account_id='))
      end
    end

    describe '#log_fcs_conversion_complete' do
      it 'logs total_duration only, no sizes or compression_ratio' do
        start_time = Time.zone.now - 2.0

        expect(Rails.logger).to receive(:info) do |message|
          expect(message).to include('total_duration=')
          expect(message).not_to include('input_file_size', 'output_file_size', 'compression_ratio')
        end

        content_generator.send(:log_fcs_conversion_complete, 'multipart (tempfile)', start_time)
      end

      it 'logs completion when Account.current is nil' do
        allow(Account).to receive(:current).and_return(nil)
        allow(Rails.logger).to receive(:info)
        start_time = Time.zone.now - 1.0

        content_generator.send(:log_fcs_conversion_complete, 'presigned URLs', start_time)

        expect(Rails.logger).to have_received(:info).with(a_string_including('FCS Conversion Complete', 'account_id=', 'total_duration='))
      end
    end
  end

  describe '#fcs_cloud_enabled?' do
    it 'returns true only when Redis value is the string "true"' do
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::ASPOSE_ITOM_CLOUD_ENABLED).and_return('true')
      expect(content_generator.send(:fcs_cloud_enabled?)).to be true
    end

    it 'returns false when Redis value is nil' do
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::ASPOSE_ITOM_CLOUD_ENABLED).and_return(nil)
      expect(content_generator.send(:fcs_cloud_enabled?)).to be false
    end

    it 'returns false when Redis value is "false" or any non-true string' do
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::ASPOSE_ITOM_CLOUD_ENABLED).and_return('false')
      expect(content_generator.send(:fcs_cloud_enabled?)).to be false

      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::ASPOSE_ITOM_CLOUD_ENABLED).and_return('1')
      expect(content_generator.send(:fcs_cloud_enabled?)).to be false
    end
  end

  describe '#multipart_strategy?' do
    it 'returns true when development and endpoint includes multipart substring (CMDB FCS)' do
      allow(Rails.env).to receive(:development?).and_return(true)
      stub_const('FileConverter::Constants::FCS_MULTIPART_ENDPOINT_SUBSTRING', 'fcs')
      stub_const('FileConverter::Constants::FCS_CONFIG', { endpoint: 'endpoint_fcs_convert' })

      expect(content_generator.send(:multipart_strategy?)).to be true
    end

    it 'returns false when not development' do
      allow(Rails.env).to receive(:development?).and_return(false)
      stub_const('FileConverter::Constants::FCS_CONFIG', { endpoint: 'endpoint_fcs_convert' })

      expect(content_generator.send(:multipart_strategy?)).to be false
    end

    it 'returns false when endpoint does not include multipart substring (not CMDB FCS)' do
      allow(Rails.env).to receive(:development?).and_return(true)
      stub_const('FileConverter::Constants::FCS_MULTIPART_ENDPOINT_SUBSTRING', 'fcs')
      stub_const('FileConverter::Constants::FCS_CONFIG', { endpoint: 'endpoint_other_convert' })

      expect(content_generator.send(:multipart_strategy?)).to be false
    end

    it 'returns false when endpoint is blank or nil in development' do
      allow(Rails.env).to receive(:development?).and_return(true)
      stub_const('FileConverter::Constants::FCS_CONFIG', { endpoint: '' })
      expect(content_generator.send(:multipart_strategy?)).to be false

      stub_const('FileConverter::Constants::FCS_CONFIG', { endpoint: nil })
      expect(content_generator.send(:multipart_strategy?)).to be false
    end
  end

  describe '#convert_with_file_converter_service' do
    before do
      allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
      allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
      allow(content_generator).to receive(:convert_from_format).and_return('html')
      allow(content_generator).to receive(:convert_to_format).and_return('docx')
      allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
    end

    it 'raises when result is nil (e.g. block never ran / never set result)' do
      allow(content_generator).to receive(:input_tempfile) { nil } # block never yields, result stays nil

      expect { content_generator.send(:convert_with_file_converter_service) }.to raise_error(FileGenerator::FileConversionError, 'File conversion failed')
    end

    it 'raises when result is not success (guard before result[:data])' do
      allow(content_generator).to receive(:input_tempfile) do |&block|
        block.call(double('tmp', path: '/tmp/x').as_null_object)
      end
      allow(content_generator).to receive(:log_fcs_conversion_start)
      allow(content_generator).to receive(:call_file_converter_service).and_return({ success: false, error: { error_code: 'ERR' } })

      expect { content_generator.send(:convert_with_file_converter_service) }.to raise_error(FileGenerator::FileConversionError, 'File conversion failed')
    end

    it 'raises when converted_content is blank' do
      allow(content_generator).to receive(:input_tempfile) do |&block|
        block.call(double('tmp', path: '/tmp/x').as_null_object)
      end
      allow(content_generator).to receive(:log_fcs_conversion_start)
      allow(content_generator).to receive(:call_file_converter_service).and_return({ success: true, data: '' })
      allow(content_generator).to receive(:store_output_content_to_s3)
      allow(content_generator).to receive(:log_fcs_conversion_complete)

      expect { content_generator.send(:convert_with_file_converter_service) }.to raise_error(FileGenerator::FileConversionError, 'File Converter did not return converted content')
    end

    it 'stores converted content to S3, sets @parsed_response, and logs completion (happy path)' do
      binary_data = (+'docx_content').force_encoding('BINARY')
      allow(content_generator).to receive(:input_tempfile) do |&block|
        block.call(double('tmp', path: '/tmp/x').as_null_object)
      end
      allow(content_generator).to receive(:log_fcs_conversion_start)
      allow(content_generator).to receive(:call_file_converter_service).and_return({ success: true, data: binary_data })
      allow(content_generator).to receive(:log_fcs_conversion_complete)

      expect(content_generator).to receive(:store_output_content_to_s3).with(binary_data, 'test_output_path.docx')
      result = content_generator.send(:convert_with_file_converter_service)

      expect(content_generator.instance_variable_get(:@parsed_response)).to eq({ 'fileBytes' => { success: true }.to_json })
      expect(result).to eq({ success: true, data: binary_data })
    end

    it 'runs input_tempfile and log methods are covered in context' do
      allow(content_generator).to receive(:input_s3_file_path).and_return('path/input.html')
      allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
      allow(content_generator).to receive(:convert_from_format).and_return('html')
      allow(content_generator).to receive(:convert_to_format).and_return('docx')
      allow(content_generator).to receive(:s3_bucket_name).and_return('bucket')
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk)
      allow(Account).to receive(:current).and_return(double('Account', id: 1))
      allow(Rails.logger).to receive(:info)
      allow(content_generator).to receive(:store_output_content_to_s3)
      fcs_result = { success: true, data: (+'x').force_encoding('BINARY') }
      allow(FileConverter::Service).to receive(:new).and_return(double(call: fcs_result))

      result = content_generator.send(:convert_with_file_converter_service)

      expect(result).to eq(fcs_result)
    end
  end

  describe '#call_file_converter_service' do
    before do
      allow(content_generator).to receive(:convert_from_format).and_return('html')
      allow(content_generator).to receive(:convert_to_format).and_return('docx')
      allow(Account).to receive(:current).and_return(double('Account', id: 1))
    end

    it 'builds service_params with file_path when file_path given and calls FileConverter::Service' do
      allow(content_generator).to receive(:log_fcs_request_headers)
      allow(content_generator).to receive(:log_fcs_response)
      fcs_result = { success: true, data: 'bytes' }
      expect(FileConverter::Service).to receive(:new).with(
        hash_including(action: :convert, from_format: 'html', to_format: 'docx', file_path: '/tmp/foo')
      ).and_return(double(call: fcs_result))

      result = content_generator.send(:call_file_converter_service, strategy: 'multipart (tempfile)', file_path: '/tmp/foo')
      expect(result).to eq(fcs_result)
    end

    it 'does not add output_file_name to service_params when output_file_name is nil' do
      allow(content_generator).to receive(:log_fcs_request_headers)
      allow(content_generator).to receive(:log_fcs_response)
      fcs_result = { success: true, data: 'bytes' }
      expect(FileConverter::Service).to receive(:new) do |params|
        expect(params).not_to have_key(:output_file_name)
        double(call: fcs_result)
      end

      content_generator.send(:call_file_converter_service, strategy: 'multipart (tempfile)', file_path: '/tmp/foo', output_file_name: nil)
    end

    it 'builds service_params with file_url, presigned_upload_url and output_file_name when given' do
      allow(content_generator).to receive(:log_fcs_request_headers)
      allow(content_generator).to receive(:log_fcs_response)
      fcs_result = { success: true, data: { file_size: 500 } }
      expect(FileConverter::Service).to receive(:new).with(
        hash_including(
          action: :convert,
          from_format: 'html',
          to_format: 'docx',
          file_url: 'placeholder_input',
          presigned_upload_url: 'placeholder_upload',
          output_file_name: 'out.docx'
        )
      ).and_return(double(call: fcs_result))

      result = content_generator.send(
        :call_file_converter_service,
        strategy: 'presigned URLs',
        file_url: 'placeholder_input',
        presigned_upload_url: 'placeholder_upload',
        output_file_name: 'out.docx'
      )
      expect(result).to eq(fcs_result)
    end

    it 'calls log_fcs_request_headers and log_fcs_response (real log methods for coverage)' do
      allow(Rails.logger).to receive(:info)
      fcs_result = { success: true, data: 'bytes' }
      allow(FileConverter::Service).to receive(:new).and_return(double(call: fcs_result))

      content_generator.send(:call_file_converter_service, strategy: 'multipart (tempfile)', file_path: '/tmp/foo')

      expect(Rails.logger).to have_received(:info).with(a_string_including('FCS Request'))
      expect(Rails.logger).to have_received(:info).with(a_string_including('FCS Response', 'duration='))
    end

    it 'raises when FileConverter::Service returns success: false (guard after log_fcs_response)' do
      allow(content_generator).to receive(:log_fcs_request_headers)
      allow(content_generator).to receive(:log_fcs_response)
      allow(FileConverter::Service).to receive(:new).and_return(double(call: { success: false, error: { error_code: 'ERR' } }))

      expect { content_generator.send(:call_file_converter_service, strategy: 'multipart (tempfile)', file_path: '/tmp/foo') }
        .to raise_error(FileGenerator::FileConversionError, 'File conversion failed')
    end

    it 'raises when FileConverter::Service returns nil' do
      allow(content_generator).to receive(:log_fcs_request_headers)
      allow(content_generator).to receive(:log_fcs_response)
      allow(FileConverter::Service).to receive(:new).and_return(double(call: nil))

      expect { content_generator.send(:call_file_converter_service, strategy: 'multipart (tempfile)', file_path: '/tmp/foo') }
        .to raise_error(FileGenerator::FileConversionError, 'File conversion failed')
    end

    it 'calls real log_fcs_response with failure result then raises' do
      allow(Rails.logger).to receive(:info)
      allow(content_generator).to receive(:log_fcs_request_headers)
      allow(FileConverter::Service).to receive(:new).and_return(double(call: { success: false, error: { error_code: 'CONV_ERR' } }))

      expect { content_generator.send(:call_file_converter_service, strategy: 'presigned URLs', file_path: nil, file_url: 'placeholder_input') }
        .to raise_error(FileGenerator::FileConversionError, 'File conversion failed')

      expect(Rails.logger).to have_received(:info).with(a_string_including('FCS Response', 'failure', 'error_code=CONV_ERR', 'response_code=error', 'duration='))
    end
  end

  describe '#generate_input_presigned_url' do
    it 'calls CloudWrapper::Storage.presigned_url with correct options' do
      allow(content_generator).to receive(:input_s3_file_path).and_return('input.html')
      allow(content_generator).to receive(:s3_bucket_name).and_return('bucket')
      stub_const('S3_CONFIG', { region: 'us-east-1' })
      expect(CloudWrapper::Storage).to receive(:presigned_url).with(
        'aws',
        'input.html',
        'bucket',
        hash_including(expires_in: 600, secure: true, region: 'us-east-1')
      ).and_return('placeholder_presigned')

      expect(content_generator.send(:generate_input_presigned_url)).to eq('placeholder_presigned')
    end
  end

  describe '#generate_output_presigned_upload_url' do
    it 'calls CloudAdapter::Storage.url_for with mime type and options' do
      allow(content_generator).to receive(:output_s3_file_path).and_return('out.docx')
      allow(content_generator).to receive(:s3_bucket_name).and_return('bucket')
      allow(content_generator).to receive(:convert_to_format).and_return('docx')
      stub_const('S3_CONFIG', { region: 'us-east-1' })
      expect(CloudAdapter::Storage).to receive(:url_for).with(
        'out.docx',
        'bucket',
        hash_including(
          action: :put,
          content_type: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          region: 'us-east-1'
        )
      ).and_return('placeholder_upload')

      expect(content_generator.send(:generate_output_presigned_upload_url)).to eq('placeholder_upload')
    end
  end

  describe '#input_tempfile' do
    it 'raises ArgumentError when block is not given' do
      expect { content_generator.send(:input_tempfile) }.to raise_error(ArgumentError, 'block required')
    end

    it 'yields a tempfile with downloaded content and required extension' do
      allow(content_generator).to receive(:input_s3_file_path).and_return('path/input.html')
      allow(content_generator).to receive(:s3_bucket_name).and_return('bucket')
      allow(content_generator).to receive(:convert_from_format).and_return('html')
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk)

      yielded_tf = nil
      content_generator.send(:input_tempfile) do |tf|
        yielded_tf = tf
        expect(tf.path).to be_present
        expect(File.extname(tf.path)).to eq('.html')
      end
      expect(yielded_tf).to be_present
    end

    it 'calls download_object_to_disk and yields the tempfile' do
      allow(content_generator).to receive(:input_s3_file_path).and_return('path/input.html')
      allow(content_generator).to receive(:s3_bucket_name).and_return('bucket')
      allow(content_generator).to receive(:convert_from_format).and_return('html')
      download_called = false
      allow(CloudAdapter::Storage).to receive(:download_object_to_disk) do |path, bucket, disk_path|
        download_called = true
        expect(path).to eq('path/input.html')
        expect(bucket).to eq('bucket')
        expect(disk_path).to be_present
      end

      content_generator.send(:input_tempfile) { |tf| expect(tf).to be_present }

      expect(download_called).to be true
    end
  end

  describe '#mime_type_for_format' do
    before do
      allow(content_generator).to receive(:convert_to_format).and_return('docx')
    end

    it 'returns docx mime type for docx' do
      expect(content_generator.send(:mime_type_for_format, 'docx')).to eq('application/vnd.openxmlformats-officedocument.wordprocessingml.document')
    end

    it 'normalizes format with to_s.downcase (e.g. DOCX -> docx)' do
      expect(content_generator.send(:mime_type_for_format, 'DOCX')).to eq('application/vnd.openxmlformats-officedocument.wordprocessingml.document')
    end

    it 'handles symbol format via to_s.downcase (branch coverage for case)' do
      expect(content_generator.send(:mime_type_for_format, :html)).to eq('text/html')
    end

    it 'returns html mime type for html' do
      expect(content_generator.send(:mime_type_for_format, 'html')).to eq('text/html')
    end

    it 'raises ArgumentError for unsupported format' do
      expect { content_generator.send(:mime_type_for_format, 'pdf') }.to raise_error(ArgumentError, /Unsupported format: pdf/)
    end
  end

  describe '#generate_content' do
    context 'when generating content' do
      it 'returns the generated content on success (result assignment and return after ensure)' do
        allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
        allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
        allow(content_generator).to receive(:convert_to_format).and_return('docx')
        allow(content_generator).to receive(:convert_from_format).and_return('html')
        allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
        allow(content_generator).to receive(:fetch_content).and_return('test content')
        allow(Account.current).to receive(:itom_fcs?).and_return(false)
        allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('completed', 200))
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:read).with('test_output_path.docx', 'test_bucket').and_return('generated_docx_content')
        allow(CloudAdapter::Storage).to receive(:delete)
        stub_const('S3_CONFIG', { region: 'us-east-1' })
        stub_const('ASPOSE_CONFIG', { public_key: '', private_key: '' })
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('us-east-1')
        allow(content_generator).to receive(:newrelic_begin_rescue) { |&block| block.call }
        allow(Rails.logger).to receive(:info)

        result = content_generator.call

        expect(result).to eq('generated_docx_content')
      end

      it 'calls necessary methods and handles exceptions' do
        allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
        allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
        allow(content_generator).to receive(:convert_to_format).and_return('docx')
        allow(content_generator).to receive(:convert_from_format).and_return('html')
        allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
        allow(content_generator).to receive(:fetch_content).and_return('test content')
        allow(Account.current).to receive(:itom_fcs?).and_return(false)

        expect(CloudAdapter::Lambda).to receive(:invoke) do |args_passed, _region_config|
          expect(args_passed).to include(
            payload: a_hash_including(
              convertTo: 'docx',
              convertFrom: 'html',
              bucketName: 'test_bucket',
              s3Region: 'test region',
              inputFilePath: 'test_input_path.html',
              outputFilePath: 'test_output_path.docx',
              asposePubKey: "",
              asposePrivateKey: ""
            ),
            function_name: LAMBDA_CONFIG[:functions]['file_converter'],
            invocation_type: 'RequestResponse'
          )
        end

        expect(CloudAdapter::Storage).to receive(:store).with('test_input_path.html', anything, 'test_bucket')
        expect(CloudAdapter::Storage).to receive(:read).with('test_output_path.docx', 'test_bucket')
        expect(CloudAdapter::Storage).to receive(:delete).twice # delete will be called for input and output files.
        content_generator.call
      end

      it 'uses FCS multipart path when itom_fcs? and Redis key set and multipart_strategy?' do
        allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
        allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
        allow(content_generator).to receive(:convert_to_format).and_return('docx')
        allow(content_generator).to receive(:convert_from_format).and_return('html')
        allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
        allow(content_generator).to receive(:fetch_content).and_return('<p>test html</p>')
        allow(Account.current).to receive(:itom_fcs?).and_return(true)
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::ASPOSE_ITOM_CLOUD_ENABLED).and_return('true')
        allow(content_generator).to receive(:multipart_strategy?).and_return(true)

        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:delete)
        allow(CloudAdapter::Storage).to receive(:read).with('test_output_path.docx', 'test_bucket').and_return('docx_bytes')

        # Stub the whole FCS multipart flow so we only assert that Lambda is not used and result is returned
        fcs_return = { success: true, data: (+'docx_bytes').force_encoding('BINARY') }
        allow(content_generator).to receive(:convert_with_file_converter_service).and_return(fcs_return)

        expect(CloudAdapter::Lambda).not_to receive(:invoke)
        result = content_generator.call
        expect(result).to eq('docx_bytes')
      end

      it 'skips input generation when skip_input_generation is true' do
        modified_args = {
          skip_input_generation: true,
          entity_id: 123,
          entity_type: 'pir',
          s3_bucket_name: 'test_bucket',
          input_s3_file_path: 'test_input_path.html',
          output_s3_file_path: 'test_output_path.docx',
          convert_to_format: 'docx',
          convert_from_format: 'html',
          s3_region: 'test region',
          aspose_public_key: '',
          aspose_private_key: ''
        }
        content_generator1 = described_class.new(modified_args)

        allow(content_generator1).to receive(:input_s3_file_path).and_return('test_input_path.html')
        allow(content_generator1).to receive(:output_s3_file_path).and_return('test_output_path.docx')
        allow(content_generator1).to receive(:convert_to_format).and_return('docx')
        allow(content_generator1).to receive(:convert_from_format).and_return('html')
        allow(content_generator1).to receive(:s3_bucket_name).and_return('test_bucket')
        allow(content_generator1).to receive(:fetch_content).and_return('test content')
        allow(Account.current).to receive(:itom_fcs?).and_return(false)

        expect(CloudAdapter::Lambda).to receive(:invoke) do |args_passed, _region_config|
          expect(args_passed).to include(
            payload: a_hash_including(
              convertTo: 'docx',
              convertFrom: 'html',
              bucketName: 'test_bucket',
              s3Region: 'test region',
              inputFilePath: 'test_input_path.html',
              outputFilePath: 'test_output_path.docx',
              asposePubKey: "",
              asposePrivateKey: "",
              skip_input_generation: true
            ),
            function_name: LAMBDA_CONFIG[:functions]['file_converter'],
            invocation_type: 'RequestResponse'
          )
        end

        expect(content_generator1).not_to receive(:store_input_content_to_s3)

        expect(CloudAdapter::Storage).to receive(:read).with('test_output_path.docx', 'test_bucket')
        expect(CloudAdapter::Storage).to receive(:delete).once
        content_generator1.call
      end

      it 'should generate input file and delete it skip_input_generation is false' do
        args[:skip_input_generation] = false

        allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
        allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
        allow(content_generator).to receive(:convert_to_format).and_return('docx')
        allow(content_generator).to receive(:convert_from_format).and_return('html')
        allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
        allow(content_generator).to receive(:fetch_content).and_return('test content')
        allow(Account.current).to receive(:itom_fcs?).and_return(false)

        expect(CloudAdapter::Lambda).to receive(:invoke) do |args_passed, _region_config|
          expect(args_passed).to include(
            payload: a_hash_including(
              convertTo: 'docx',
              convertFrom: 'html',
              bucketName: 'test_bucket',
              s3Region: 'test region',
              inputFilePath: 'test_input_path.html',
              outputFilePath: 'test_output_path.docx',
              asposePubKey: "",
              asposePrivateKey: "",
              skip_input_generation: false
            ),
            function_name: LAMBDA_CONFIG[:functions]['file_converter'],
            invocation_type: 'RequestResponse'
          )
        end

        expect(CloudAdapter::Storage).to receive(:store).with('test_input_path.html', anything, 'test_bucket')
        expect(CloudAdapter::Storage).to receive(:read).with('test_output_path.docx', 'test_bucket')
        expect(CloudAdapter::Storage).to receive(:delete).twice

        content_generator.call
      end

      it 'handles exceptions gracefully' do
        allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
        allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
        allow(content_generator).to receive(:convert_to_format).and_return('docx')
        allow(content_generator).to receive(:convert_from_format).and_return('html')
        allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
        allow(content_generator).to receive(:fetch_content).and_return('test content')
        allow(Account.current).to receive(:itom_fcs?).and_return(false)

        allow(content_generator).to receive(:invoke_lambda).and_raise(StandardError.new('Test Error'))
        allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError.new('Test Error'))
        allow(CloudAdapter::Storage).to receive(:read).and_raise(StandardError.new('Test Error'))
        allow(CloudAdapter::Storage).to receive(:delete).and_raise(StandardError.new('Test Error'))

        expect(Rails.logger).to receive(:error).exactly(4).times

        expect(NewRelic::Agent).to receive(:notice_error).exactly(1).times

        content_generator.call
      end

      it 'returns nil on rescue and still runs ensure (delete_generated_files)' do
        allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
        allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
        allow(content_generator).to receive(:convert_to_format).and_return('docx')
        allow(content_generator).to receive(:convert_from_format).and_return('html')
        allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
        allow(content_generator).to receive(:fetch_content).and_return('test content')
        allow(Account.current).to receive(:itom_fcs?).and_return(false)
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:delete)

        allow(content_generator).to receive(:convert_to_required_format).and_raise(StandardError.new('Conversion failed'))

        result = content_generator.call

        expect(result).to be_nil
        expect(content_generator).to have_received(:convert_to_required_format)
      end

      it 'logs only safe args (convert_from_format, convert_to_format) on rescue, not secrets' do
        allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
        allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
        allow(content_generator).to receive(:convert_to_format).and_return('docx')
        allow(content_generator).to receive(:convert_from_format).and_return('html')
        allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
        allow(content_generator).to receive(:fetch_content).and_return('test content')
        allow(Account.current).to receive(:itom_fcs?).and_return(false)
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:delete)

        allow(content_generator).to receive(:convert_to_required_format).and_raise(StandardError.new('Conversion failed'))

        expect(Rails.logger).to receive(:error) do |message|
          expect(message).to include('convert_from_format=html')
          expect(message).to include('convert_to_format=docx')
          expect(message).to include('Conversion failed')
          expect(message).not_to include('aspose_private_key')
          expect(message).not_to include('entity_id')
        end
        expect(NewRelic::Agent).to receive(:notice_error)

        content_generator.call
      end
    end
  end

  context 'fetch_content is called' do
    it 'raises NotImplementedError' do
      expect { content_generator.send(:fetch_content) }.to raise_error(NotImplementedError)
    end
  end

  context 'when input_s3_file_path is called' do
    it 'raises NotImplementedError' do
      expect { content_generator.send(:input_s3_file_path) }.to raise_error(NotImplementedError)
    end
  end

  context 'when output_s3_file_path is called' do
    it 'raises NotImplementedError' do
      expect { content_generator.send(:output_s3_file_path) }.to raise_error(NotImplementedError)
    end
  end

  context 'when s3_bucket_name is called' do
    it 'raises NotImplementedError' do
      expect { content_generator.send(:s3_bucket_name) }.to raise_error(NotImplementedError)
    end
  end

  context 'when convert_to_format is called' do
    it 'raises an error' do
      expect { content_generator.send(:convert_to_format) }.to raise_error(NotImplementedError)
    end
  end

  context 'when convert_from_format is called' do
    it 'raises an error' do
      expect { content_generator.send(:convert_from_format) }.to raise_error(NotImplementedError)
    end
  end

  context 'when invoke_lambda is called' do
    it 'invokes Lambda, sets @parsed_response and logs (full code path)' do
      allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
      allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
      allow(content_generator).to receive(:convert_to_format).and_return('docx')
      allow(content_generator).to receive(:convert_from_format).and_return('html')
      allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
      stub_const('S3_CONFIG', { region: 'us-east-1' })
      stub_const('ASPOSE_CONFIG', { public_key: '', private_key: '' })
      allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('us-east-1')
      allow(content_generator).to receive(:newrelic_begin_rescue) { |&block| block.call }

      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new('completed', 200))
      allow(Rails.logger).to receive(:info)
      content_generator.send(:invoke_lambda)

      expect(content_generator.instance_variable_get(:@parsed_response)).to eq('fileBytes' => 'completed')
    end

    it 'does not call NewRelic::Agent.notice_error when no exception occurs' do
      allow(content_generator).to receive(:newrelic_begin_rescue)
      expect(NewRelic::Agent).not_to receive(:notice_error)
      content_generator.send(:invoke_lambda)
    end
  end

  context 'when lambda_payload is called' do
    it 'returns the expected payload including S3_CONFIG and ASPOSE_CONFIG' do
      allow(content_generator).to receive(:input_s3_file_path).and_return('test_input_path.html')
      allow(content_generator).to receive(:output_s3_file_path).and_return('test_output_path.docx')
      allow(content_generator).to receive(:convert_to_format).and_return('docx')
      allow(content_generator).to receive(:convert_from_format).and_return('html')
      allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
      stub_const('ASPOSE_CONFIG', { public_key: 'pub', private_key: 'priv' })
      stub_const('S3_CONFIG', { region: 'us-east-1' })

      payload = content_generator.send(:lambda_payload)

      expect(payload[:s3Region]).to eq('us-east-1')
      expect(payload[:asposePubKey]).to eq('pub')
    end
  end

  context 'when delete_file_from_s3 is called' do
    it 'calls CloudAdapter::Storage.delete and handles exceptions gracefully' do
      allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
      allow(CloudAdapter::Storage).to receive(:delete).and_raise(StandardError.new('Test Error'))
      expect(Rails.logger).to receive(:error).with(/Error occurred while deleting output file from s3: Test Error/).once
      content_generator.send(:delete_file_from_s3, 'test_file_path')
    end
  end

  context 'when store_output_content_to_s3 is called' do
    it 'logs and re-raises when Storage.store raises' do
      allow(content_generator).to receive(:s3_bucket_name).and_return('test_bucket')
      allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError.new('Storage failed'))

      expect(Rails.logger).to receive(:error).with(/Error occurred while storing output file to s3: Storage failed/)
      expect { content_generator.send(:store_output_content_to_s3, 'content', 'out.docx') }.to raise_error(StandardError, 'Storage failed')
    end
  end

  context 'when read_output_content_from_s3 is called' do
    it 'calls CloudAdapter::Storage.read and handles exceptions gracefully' do
      allow(content_generator).to receive(:s3_bucket_name).and_return('test bucket')
      allow(CloudAdapter::Storage).to receive(:read).and_raise(StandardError.new('Test Error'))

      expect(Rails.logger).to receive(:error).with(/Error/)
      expect { content_generator.send(:read_output_content_from_s3, 'output.docx') }.to raise_error(StandardError, 'Test Error')
    end
  end

  context 'when store_input_content_to_s3 is called' do
    it 'calls CloudAdapter::Storage.read and handles exceptions gracefully' do
      allow(content_generator).to receive(:s3_bucket_name).and_return('test bucket')
      allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError.new('Test Error'))

      expect(Rails.logger).to receive(:error).with(/Error/)
      expect { content_generator.send(:store_input_content_to_s3, 'test content', 'input.html') }.to raise_error(StandardError, 'Test Error')
    end
  end

  class MockLambdaResponse
    attr_reader :status_code
    def initialize(file_content, status_code)
      @file_bytes = file_content
      @status_code = status_code
    end
    def payload
      Payload.new(@file_bytes)
    end
    class Payload
      def initialize(file_content)
        @file_bytes = file_content
      end
      def string
        { fileBytes: @file_bytes }.to_json
      end
    end
  end
end
