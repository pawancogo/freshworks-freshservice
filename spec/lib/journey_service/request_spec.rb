# frozen_string_literal: true

require 'spec_helper'

# rubocop:disable all
RSpec.describe JourneyService::Request do
  let(:path) { 'http://example.com/api' }
  let(:method) { :get }
  let(:uuid) { 'test-uuid' }
  let(:headers) { { 'Content-Type' => 'application/json' } }
  let(:payload) { { key: 'value' } }
  let(:additional_info) { { timeout: 30 } }
  let(:circuit) { double('Circuitbox::Circuit') }
  let(:typhoeus_request) { double('Typhoeus::Request') }
  let(:response) { double('Typhoeus::Response') }
  let(:logger) { instance_double(JourneyService::Logger) }

  before do
    allow(JourneyService::Logger).to receive(:new).with(uuid).and_return(logger)
    allow(logger).to receive(:log_info)
    allow(Circuitbox).to receive(:circuit).and_return(circuit)
    allow(circuit).to receive(:run).and_yield
    allow(Typhoeus::Request).to receive(:new).and_return(typhoeus_request)
    allow(typhoeus_request).to receive(:on_failure)
    allow(typhoeus_request).to receive(:on_success)
    allow(typhoeus_request).to receive(:run)
    allow(CircuitConstants).to receive_message_chain(:get_config, :[]).with(:journey_service)
  end

  describe '#initialize' do
    it 'creates a new request with correct parameters' do
      expect(Typhoeus::Request).to receive(:new).with(
        path,
        method: method,
        params: payload,
        headers: headers,
        accept_encoding: 'gzip, deflate',
        timeout: 30
      )
      described_class.new(path, method, uuid, headers, payload, additional_info)
    end

    it 'uses default timeout when not specified' do
      expect(Typhoeus::Request).to receive(:new).with(
        path,
        method: method,
        params: payload,
        headers: headers,
        accept_encoding: 'gzip, deflate',
        timeout: described_class::TIMEOUT
      )
      described_class.new(path, method, uuid, headers, payload)
    end
  end

  describe '#attach_callbacks' do
    let(:request) { described_class.new(path, method, uuid, headers, payload) }

    it 'attaches success and failure callbacks' do
      expect(typhoeus_request).to receive(:on_failure)
      expect(typhoeus_request).to receive(:on_success)
      request.attach_callbacks
    end
  end

  describe '#handle_response' do
    let(:request) { described_class.new(path, method, uuid, headers, payload) }
    let(:response_object) { instance_double(JourneyService::Response) }

    context 'with successful response' do
      before do
        allow(response).to receive(:code).and_return(200)
        allow(response).to receive(:body).and_return('{"status": "success"}')
        allow(JourneyService::Response).to receive(:new).with(response).and_return(response_object)
        allow(response_object).to receive(:code).and_return(200)
      end

      it 'creates response object and logs details' do
        expect(JourneyService::Response).to receive(:new).with(response)
        expect(logger).to receive(:log_info)
        request.handle_response(response)
      end
    end

    context 'with retryable error - 5xx' do
      before do
        allow(response).to receive(:code).and_return(500)
        allow(response).to receive(:body).and_return('{"error": "server error"}')
        allow(JourneyService::Response).to receive(:new).with(response).and_return(response_object)
        allow(response_object).to receive(:code).and_return(500)
        allow(response_object).to receive(:timed_out?).and_return(false)
        request.instance_variable_set(:@response, response_object)
      end

      it 'retries the request' do
        expect(typhoeus_request).to receive(:run)
        request.handle_response(response)
      end

      it 'respects retry count limit' do
        request.instance_variable_set(:@retry_attempts, described_class::RETRY_COUNT)
        expect(typhoeus_request).not_to receive(:run)
        request.handle_response(response)
      end
    end

    context 'with retryable error - 429' do
      before do
        allow(response).to receive(:code).and_return(429)
        allow(response).to receive(:body).and_return('{"error": "server error"}')
        allow(JourneyService::Response).to receive(:new).with(response).and_return(response_object)
        allow(response_object).to receive(:code).and_return(429)
        allow(response_object).to receive(:timed_out?).and_return(false)
        request.instance_variable_set(:@response, response_object)
      end

      it 'retries the request' do
        expect(typhoeus_request).to receive(:run)
        allow(request).to receive(:sleep)
        request.handle_response(response)
      end

      it 'respects retry count limit' do
        request.instance_variable_set(:@retry_attempts, described_class::RETRY_COUNT)
        expect(typhoeus_request).not_to receive(:run)
        request.handle_response(response)
      end

      it 'sleeps with exponential backoff' do
        expect(request).to receive(:sleep).with(2**1)
        allow(typhoeus_request).to receive(:run)
        request.handle_response(response)
      end

      it 'sleeps with correct backoff for multiple retries' do
        request.instance_variable_set(:@retry_attempts, 1)
        expect(request).to receive(:sleep).with(2**2)
        allow(typhoeus_request).to receive(:run)
        request.handle_response(response)
      end
    end
  end

  describe '#handle_failure' do
    let(:request) { described_class.new(path, method, uuid, headers, payload) }
    let(:response_object) { instance_double(JourneyService::Response, code: nil, timed_out?: true) }

    context 'with timeout' do
      before do
        request.instance_variable_set(:@response, response_object)
      end

      it 'notices timeout error' do
        expect(NewRelic::Agent).to receive(:notice_error).with(
          instance_of(JourneyService::Errors::RequestTimedOutException)
        ).ordered

        expect(NewRelic::Agent).to receive(:notice_error).with(
          instance_of(JourneyService::Errors::DefaultException)
        ).ordered

        request.handle_failure
      end
    end

    shared_examples 'handles error' do |code, error_class|
      let(:response_object) { instance_double(JourneyService::Response, code: code, timed_out?: false) }

      before do
        request.instance_variable_set(:@response, response_object)
      end

      it "notices #{error_class} error" do
        expect(NewRelic::Agent).to receive(:notice_error).with(
          instance_of(error_class)
        )
        request.handle_failure
      end
    end

    it_behaves_like 'handles error', 400, JourneyService::Errors::BadRequestException
    it_behaves_like 'handles error', 401, JourneyService::Errors::AuthorizationException
    it_behaves_like 'handles error', 404, JourneyService::Errors::NotFoundException
    it_behaves_like 'handles error', 409, JourneyService::Errors::VersionConflictException
    it_behaves_like 'handles error', 429, JourneyService::Errors::IndexRejectedException
    it_behaves_like 'handles error', 500, JourneyService::Errors::InternalServerException
    it_behaves_like 'handles error', 503, JourneyService::Errors::ServiceUnavailableException
    it_behaves_like 'handles error', 999, JourneyService::Errors::DefaultException
  end

  describe '#log_details' do
    let(:request) { described_class.new(path, method, uuid, headers, payload) }

    it 'delegates to logger' do
      expect(logger).to receive(:log_info).with(typhoeus_request, request.response, {})
      request.log_details(typhoeus_request)
    end
  end

  describe '#circuit' do
    let(:request) { described_class.new(path, method, uuid, headers, payload) }
    let(:circuit_config) { { option: 'value' } }

    it 'creates circuit with correct configuration' do
      expect(Circuitbox).to receive(:circuit).with(:journey_service, circuit_config)
      expect(CircuitConstants).to receive_message_chain(:get_config, :[])
        .with(:journey_service).and_return(circuit_config)
      request.send(:circuit)
    end
  end
end
# rubocop:enable all
