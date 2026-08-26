# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Solution::KnowledgeCue::KbaseInsightsV1Handler do
  context 'when the request is a GET request' do
    it 'calls v1 response handler' do
      params = {path: 'suggested_cues', method: :GET, cue_id: 1}
      ml_response_double = double('MlService::Client', execute: {})
      allow(MlService::Client).to receive(:new).with(params: {method: :GET, url: "api/kb_insights/v1/cues?account_id=#{@account.id}", body: nil}).and_return(ml_response_double)
      allow(Solution::KnowledgeCue::KbaseInsightsV1ResponseHandler).to receive(:new).with(
        ml_response: ml_response_double.execute,
        params: params
      ).and_return(double('KbaseInsightsV1ResponseHandler', call: 'success'))
      expect(Solution::KnowledgeCue::KbaseInsightsV1Handler.new(params: params).call).to eq('success')
    end
  end
  context 'when the request is not GET request' do
    it 'calls ml response' do
      params = {path: 'suggested_cues', method: :POST}
      ml_response_double = double('MlService::Client', execute: 'success')
      allow(MlService::Client).to receive(:new).with(params: {method: :POST, url: "api/kb_insights/v1/cues?account_id=#{@account.id}", body: nil}).and_return(ml_response_double)
      expect(Solution::KnowledgeCue::KbaseInsightsV1Handler.new(params: params).call).to eq('success')
    end
  end
end
