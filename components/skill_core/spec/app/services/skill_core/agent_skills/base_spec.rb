# frozen_string_literal: true
require_relative '../../../../spec_helper'

RSpec.describe SkillCore::AgentSkills::Base, type: :service do
  let(:params) { { agent_id: 1, skill_id: 123 } }
  let(:service) { described_class.new(params: params) }
  let(:gateway_service) { double('gateway_service') }
  let(:gateway_response) { double('gateway_response') }
  let(:success_response_body) { { data: 'success' }.to_json }
  let(:error_response_body) { { error: 'error message' }.to_json }

  before do
    allow(SkillCore::RouteIq::Gateway::Service).to receive(:new).and_return(gateway_service)
    allow(SkillCore::Logger).to receive(:log_error)
    allow(Account).to receive(:current).and_return(double(id: 1))
  end

  describe '#initialize' do
    it 'sets params correctly' do
      expect(service.params).to eq(params)
    end

    it 'initializes response, error, and status_code as nil' do
      expect(service.response).to be_nil
      expect(service.error).to be_nil
      expect(service.status_code).to be_nil
    end
  end

  describe '#call' do
    context 'when gateway service is successful' do
      before do
        allow(gateway_response).to receive(:status).and_return(200)
        allow(gateway_response).to receive(:body).and_return(success_response_body)
        allow(gateway_service).to receive(:perform).and_return(gateway_response)
      end

      it 'calls gateway service with correct parameters' do
        expect(service).to receive(:endpoint).and_return('/test-endpoint')
        expect(service).to receive(:http_method).and_return(:get)
        expect(service).to receive(:payload).and_return({})

        expect(SkillCore::RouteIq::Gateway::Service).to receive(:new).with(
          endpoint: '/test-endpoint',
          method: :get,
          payload: {}
        ).and_return(gateway_service)

        service.call
      end

      it 'sets status_code from gateway response' do
        allow(service).to receive(:endpoint).and_return('/test')
        allow(service).to receive(:http_method).and_return(:get)

        service.call
        expect(service.status_code).to eq(200)
      end

      it 'processes successful response correctly' do
        allow(service).to receive(:endpoint).and_return('/test')
        allow(service).to receive(:http_method).and_return(:get)

        service.call
        expect(service.response).to eq({ 'data' => 'success' })
        expect(service.error).to be_nil
      end
    end

    context 'when gateway service returns error status' do
      before do
        allow(gateway_response).to receive(:status).and_return(400)
        allow(gateway_response).to receive(:body).and_return(error_response_body)
        allow(gateway_service).to receive(:perform).and_return(gateway_response)
        allow(service).to receive(:endpoint).and_return('/test')
        allow(service).to receive(:http_method).and_return(:get)
      end

      it 'sets error from response body' do
        service.call
        expect(service.error).to eq({ 'error' => 'error message' })
        expect(service.response).to be_nil
        expect(service.status_code).to eq(400)
      end
    end

    context 'when gateway response has invalid JSON' do
      before do
        allow(gateway_response).to receive(:status).and_return(200)
        allow(gateway_response).to receive(:body).and_return('invalid json')
        allow(gateway_service).to receive(:perform).and_return(gateway_response)
        allow(service).to receive(:endpoint).and_return('/test')
        allow(service).to receive(:http_method).and_return(:get)
      end

      it 'sets error to response body when JSON parsing fails' do
        service.call
        expect(service.error).to eq('invalid json')
        expect(service.response).to be_nil
        expect(service.status_code).to eq(200)
      end
    end

    context 'when an exception occurs' do
      let(:exception) { StandardError.new('Network error') }

      before do
        allow(gateway_service).to receive(:perform).and_raise(exception)
        allow(service).to receive(:endpoint).and_return('/test')
        allow(service).to receive(:http_method).and_return(:get)
      end

      it 'logs the error and sets error message' do
        service.call

        expect(SkillCore::Logger).to have_received(:log_error).with(
          exception: exception,
          current_account_id: 1
        )
        expect(service.error).to eq('Network error')
        expect(service.status_code).to eq(500)
      end

      it 'returns self when exception occurs' do
        result = service.call
        expect(result).to eq(service)
      end
    end
  end

  describe '#success?' do
    context 'when error is nil and status_code is in success range' do
      before do
        service.instance_variable_set(:@error, nil)
        service.instance_variable_set(:@status_code, 200)
      end

      it 'returns true' do
        expect(service.success?).to be true
      end
    end

    context 'when error is present' do
      before do
        service.instance_variable_set(:@error, 'some error')
        service.instance_variable_set(:@status_code, 200)
      end

      it 'returns false' do
        expect(service.success?).to be false
      end
    end

    context 'when status_code is outside success range' do
      before do
        service.instance_variable_set(:@error, nil)
        service.instance_variable_set(:@status_code, 400)
      end

      it 'returns false' do
        expect(service.success?).to be false
      end
    end

    context 'when status_code is on the boundary of success range' do
      it 'returns true for 200' do
        service.instance_variable_set(:@error, nil)
        service.instance_variable_set(:@status_code, 200)
        expect(service.success?).to be true
      end

      it 'returns true for 299' do
        service.instance_variable_set(:@error, nil)
        service.instance_variable_set(:@status_code, 299)
        expect(service.success?).to be true
      end

      it 'returns false for 199' do
        service.instance_variable_set(:@error, nil)
        service.instance_variable_set(:@status_code, 199)
        expect(service.success?).to be false
      end

      it 'returns false for 300' do
        service.instance_variable_set(:@error, nil)
        service.instance_variable_set(:@status_code, 300)
        expect(service.success?).to be false
      end
    end
  end

  describe 'private methods' do
    describe '#endpoint' do
      it 'raises NotImplementedError' do
        expect { service.send(:endpoint) }.to raise_error(NotImplementedError, 'Subclass must implement `endpoint`')
      end
    end

    describe '#http_method' do
      it 'raises NotImplementedError' do
        expect { service.send(:http_method) }.to raise_error(NotImplementedError, 'Subclass must implement `http_method`')
      end
    end

    describe '#payload' do
      it 'returns empty hash by default' do
        expect(service.send(:payload)).to eq({})
      end
    end

    describe '#process_response' do
      context 'with valid JSON and success status' do
        before do
          service.instance_variable_set(:@status_code, 200)
        end

        it 'calls succeed with parsed response' do
          expect(service).to receive(:succeed).with({ 'data' => 'test' })
          service.send(:process_response, double(body: { data: 'test' }.to_json))
        end
      end

      context 'with valid JSON and error status' do
        before do
          service.instance_variable_set(:@status_code, 400)
        end

        it 'calls fail with parsed response' do
          expect(service).to receive(:fail).with({ 'error' => 'test error' })
          service.send(:process_response, double(body: { error: 'test error' }.to_json))
        end
      end

      context 'with invalid JSON' do
        it 'calls fail with raw body' do
          expect(service).to receive(:fail).with('invalid json')
          service.send(:process_response, double(body: 'invalid json'))
        end
      end
    end

    describe '#succeed' do
      it 'sets response and returns self' do
        data = { success: true }
        result = service.send(:succeed, data)

        expect(service.response).to eq(data)
        expect(result).to eq(service)
      end
    end

    describe '#fail' do
      it 'sets error and returns self' do
        message = 'Error occurred'
        result = service.send(:fail, message)

        expect(service.error).to eq(message)
        expect(result).to eq(service)
      end
    end
  end
end
