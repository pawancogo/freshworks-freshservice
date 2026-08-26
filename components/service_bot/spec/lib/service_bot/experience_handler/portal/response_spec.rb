# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Portal::Response, type: :unit do
  let(:params) do
    {
      action_id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE',
      context: { user_id: 123 },
      metadata: {
        request_id: 'req-123',
        conversation_id: 'conv-456',
        trace_id: 'trace-789'
      }
    }
  end

  describe '#initialize' do
    it 'assigns params with indifferent access' do
      response = described_class.new(params)
      expect(response.instance_variable_get(:@params)).to eq(params.with_indifferent_access)
    end

    it 'sets default values' do
      response = described_class.new(params)
      expect(response.instance_variable_get(:@data)).to be_nil
      expect(response.instance_variable_get(:@error)).to be_nil
      expect(response.instance_variable_get(:@response_code)).to eq(200)
    end

    it 'sets custom values' do
      data = { message: 'Success' }
      error = { code: 'ERROR', message: 'Failed' }
      response = described_class.new(params, data: data, error: error, response_code: 400)

      expect(response.instance_variable_get(:@data)).to eq(data)
      expect(response.instance_variable_get(:@error)).to eq(error)
      expect(response.instance_variable_get(:@response_code)).to eq(400)
    end
  end

  describe '#success?' do
    it 'returns true for 2xx status codes' do
      expect(described_class.new(params, response_code: 200).success?).to be true
      expect(described_class.new(params, response_code: 201).success?).to be true
      expect(described_class.new(params, response_code: 299).success?).to be true
    end

    it 'returns false for non-2xx status codes' do
      expect(described_class.new(params, response_code: 400).success?).to be false
      expect(described_class.new(params, response_code: 500).success?).to be false
      expect(described_class.new(params, response_code: 100).success?).to be false
    end
  end

  describe '#call' do
    it 'renders success view when response_code is 2xx' do
      response = described_class.new(params, data: { message: 'Success' })
      result = response.call

      expect(result[:response_code]).to eq(200)
      expect(result[:response_data][:success]).to be true
      expect(result[:response_data][:data]).to eq({ message: 'Success' })
      expect(result[:response_data][:error]).to be_nil
    end

    it 'renders failure view when response_code is not 2xx' do
      error = { code: 'ERROR', message: 'Failed' }
      response = described_class.new(params, error: error, response_code: 400)
      result = response.call

      expect(result[:response_code]).to eq(400)
      expect(result[:response_data][:success]).to be false
      expect(result[:response_data][:error]).to eq(error)
      expect(result[:response_data][:data]).to be_nil
    end
  end

  describe 'helper methods' do
    subject(:response) { described_class.new(params) }

    describe '#action_id' do
      it 'returns action_id from params' do
        expect(response.action_id).to eq('FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE')
      end
    end

    describe '#context' do
      it 'returns context from params' do
        expect(response.context).to eq({ "user_id" => 123 })
      end

      it 'returns empty hash when context is not present' do
        params_without_context = params.except(:context)
        response = described_class.new(params_without_context)
        expect(response.context).to eq({})
      end
    end

    describe '#metadata' do
      it 'returns metadata with all required fields' do
        metadata = response.metadata

        expect(metadata).to include(
          request_id: 'req-123',
          conversation_id: 'conv-456',
          trace_id: 'trace-789',
          version: 'v1'
        )
      end

      it 'excludes nil values from metadata' do
        params_with_nil_metadata = params.merge(
          metadata: {
            request_id: nil,
            conversation_id: 'conv-456',
            trace_id: nil
          }
        )
        response = described_class.new(params_with_nil_metadata)
        metadata = response.metadata

        expect(metadata).to include(
          conversation_id: 'conv-456',
          version: 'v1'
        )
        expect(metadata).not_to include(:request_id, :trace_id)
      end
    end
  end
end
