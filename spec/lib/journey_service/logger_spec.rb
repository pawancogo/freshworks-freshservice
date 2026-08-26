# frozen_string_literal: true

require 'spec_helper'

# rubocop:disable all
RSpec.describe JourneyService::Logger do
  let(:uuid) { 'test-uuid' }
  let(:logger) { described_class.new(uuid) }
  let(:request) do
    double('Request',
      url: 'http://example.com/api',
      original_options: {
        method: :get,
        params: { key: 'value' }
      }
    )
  end
  let(:response) { double('Response', code: 200) }
  let(:additional_info) { { timeout: 30 } }
  let(:timestamp) { '2024-01-01 12:00:00.000' }

  before do
    allow(Time.zone).to receive_message_chain(:now, :utc, :strftime)
      .with('%Y-%m-%d %H:%M:%S.%L')
      .and_return(timestamp)
  end

  describe '#initialize' do
    context 'when uuid is provided' do
      it 'sets the log_uuid' do
        expect(logger.log_uuid).to eq(uuid)
      end
    end

    context 'when uuid is not provided' do
      let(:generated_uuid) { 'generated-uuid' }

      before do
        allow(UUIDTools::UUID).to receive_message_chain(:timestamp_create, :hexdigest)
          .and_return(generated_uuid)
      end

      it 'generates a new uuid' do
        expect(described_class.new(nil).log_uuid).to eq(generated_uuid)
      end
    end
  end

  describe '#log_info' do
    let(:expected_log_message) do
      [
        "request_method=get",
        "endpoint=http://example.com/api",
        "response_code=200",
        "timeout=30",
        "request_params={key: \"value\"}"
      ].join(', ')
    end

    it 'logs request information' do
      expect(FsLogger).to receive(:journey_service_requests)
        .with("[#{uuid}] [#{timestamp}] #{expected_log_message}")
      
      logger.log_info(request, response, additional_info)
    end

    context 'when logging fails' do
      let(:error_message) { 'Logging failed' }
      
      before do
        allow(FsLogger).to receive(:journey_service_requests)
          .and_raise(StandardError.new(error_message))
      end

      it 'handles exceptions gracefully' do
        expect(Rails.logger).to receive(:error)
          .with("[#{uuid}] Exception occurred while logging :: #{error_message}")
        expect(NewRelic::Agent).to receive(:notice_error)
          .with(instance_of(StandardError))

        logger.log_info(request, response, additional_info)
      end
    end

    context 'without request params' do
      let(:request_without_params) do
        double('Request',
          url: 'http://example.com/api',
          original_options: { method: :get }
        )
      end

      it 'logs without request params' do
        expected_message = [
          "request_method=get",
          "endpoint=http://example.com/api",
          "response_code=200",
          "timeout=30"
        ].join(', ')

        expect(FsLogger).to receive(:journey_service_requests)
          .with("[#{uuid}] [#{timestamp}] #{expected_message}")
        
        logger.log_info(request_without_params, response, additional_info)
      end
    end
  end

  describe '#timestamp' do
    it 'returns formatted UTC timestamp' do
      expect(logger.send(:timestamp)).to eq(timestamp)
    end
  end
end
# rubocop:enable all
