# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Freddy::GenerativeAi::WritingAssistant::GenerateText do
  let(:params) do
    ActionController::Parameters.new({
      'text' => Faker::Lorem.sentence,
      'target_lang' => 'en',
      'context' => {
        'account_domain' => Faker::Internet.domain_name,
        'channel_name' => Faker::Lorem.word,
        'context_type' => Faker::Lorem.word,
        'ti' => Random.uuid,
        'user_id' => Faker::Number.number(digits: 8).to_i
      }
    })
  end

  describe '#call' do
    context 'when path is expand_text_path' do
      it 'returns success when freddy call is successful' do
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}api/v1/agent-assist/text/expand").to_return(body: { request_id: Random.uuid }.to_json, status: 202)
        response = Freddy::GenerativeAi::WritingAssistant::GenerateText.new(params: params, path: :expand_text_path).call
        expect(response).to eq({ data: { success: true }, status: :accepted })
      end
    end

    context 'when path is rephrase_text_path' do
      it 'returns success when freddy call is successful' do
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}api/v1/agent-assist/text/rephrase").to_return(body: { request_id: Random.uuid }.to_json, status: 202)
        response = Freddy::GenerativeAi::WritingAssistant::GenerateText.new(params: params, path: :rephrase_text_path).call
        expect(response).to eq({ data: { success: true }, status: :accepted })
      end
    end

    context 'when path is tone_enhancer_path' do
      it 'returns success when freddy call is successful' do
        params['tone'] = 'professional'
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}api/v1/agent-assist/text/tone-enhancer").to_return(body: { request_id: Random.uuid }.to_json, status: 202)
        response = Freddy::GenerativeAi::WritingAssistant::GenerateText.new(params: params, path: :tone_enhancer_path).call
        expect(response).to eq({ data: { success: true }, status: :accepted })
      end
    end

    context 'when freddy call fails due to incorrect payload' do
      let(:response_body) do
        { 'status': 'BAD_REQUEST', 'errors': [
          {
            'message': 'text: must not be null',
            'key': 'unknown'
          }]
        }
      end

      it 'returns error' do
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}api/v1/agent-assist/text/expand").to_return(body: response_body.to_json, status: 400)
        response = Freddy::GenerativeAi::WritingAssistant::GenerateText.new(params: params, path: :expand_text_path).call
        expect(response).to eq({ data: response_body.to_json, status: 400 })
      end
    end

    context 'when freddy call fails due to invalid account ID' do
      let(:response_body) do
        { 'status': 'NOT_FOUND', 'errors': [
          {
            'message': 'Cortex not found.',
            'key': 'cortex_not_found'
          }]
        }
      end

      it 'returns error' do
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}api/v1/agent-assist/text/expand").to_return(body: response_body.to_json, status: 404)
        response = Freddy::GenerativeAi::WritingAssistant::GenerateText.new(params: params, path: :expand_text_path).call
        expect(response).to eq({ data: response_body.to_json, status: 404 })
      end
    end
  end

  describe '#payload' do
    context 'when incorrect account domain passed' do
      it 'replace the account domain with correct domain' do
        response = Freddy::GenerativeAi::WritingAssistant::GenerateText.new(params: params, path: :expand_text_path).send(:payload)
        expect(response[:context][:account_domain]).to eq(Account.current.full_domain)
      end
    end

    context 'when extra extra params passed from frontend' do
      it 'takes only correct params and process the request' do
        params['tone'] = 'professional'
        params['extra_params'] = 'value'
        stub_request(:post, "#{MlServiceConfig[:freddy_advice][:base_path]}api/v1/agent-assist/text/tone-enhancer").to_return(body: { request_id: Random.uuid }.to_json, status: 202)
        generate_text = Freddy::GenerativeAi::WritingAssistant::GenerateText.new(params: params, path: :tone_enhancer_path)
        # checking the used params accepted
        expect(generate_text.instance_variable_get(:@params).keys).to include('tone')
        # checking the not used params got discard
        expect(generate_text.instance_variable_get(:@params).keys).not_to include('extra_params')
        expect(generate_text.call).to eq({ data: { success: true }, status: :accepted })
      end
    end
  end
end
