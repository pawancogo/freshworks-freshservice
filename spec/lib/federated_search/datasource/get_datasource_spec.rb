# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FederatedSearch::Datasource::GetDatasource do
  describe '#call' do
    it 'calls get datasource api with valid values' do
      response_double = double('response', body: {})
      datasource_id = 1
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        request_method: :get,
        url: "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources/#{datasource_id}",
        headers: FederatedSearch::HEADERS,
        handler_type: :search
      ).and_return(double('VirtualAgentProxy', call: response_double))
      expect(FederatedSearch::Datasource::GetDatasource.new(datasource_id: datasource_id).call).to eq({})
    end
  end
end
