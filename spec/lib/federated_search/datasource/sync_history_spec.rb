# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FederatedSearch::Datasource::SyncHistory do
  describe '#call' do
    it 'calls get SyncHistory api with valid values' do
      datasource_id = 1
      response_double = double('response', body: {results: []})
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        request_method: :get,
        url: "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources/#{datasource_id}/history",
        headers: FederatedSearch::HEADERS,
        handler_type: :search
      ).and_return(double('VirtualAgentProxy', call: response_double))
      expect(FederatedSearch::Datasource::SyncHistory.new(datasource_id: datasource_id).call).to eq([])
    end
  end
end
