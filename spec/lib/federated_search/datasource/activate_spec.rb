# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FederatedSearch::Datasource::Activate do
  describe '#call' do
    it 'calls activate api with valid values' do
      datasource_id = 1
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        request_method: :put,
        url: "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources/#{datasource_id}/activate",
        headers: FederatedSearch::HEADERS,
        handler_type: :search
      ).and_return(double('VirtualAgentProxy', call: 'success'))
      expect(FederatedSearch::Datasource::Activate.new(datasource_id: datasource_id).call).to eq('success')
    end
  end
end
