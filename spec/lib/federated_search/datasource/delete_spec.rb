# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FederatedSearch::Datasource::Delete do
  describe '#call' do
    it 'calls delete api with valid values' do
      datasource_id = 1
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        request_method: :delete,
        url: "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources/#{datasource_id}",
        headers: FederatedSearch::HEADERS,
        handler_type: :search
      ).and_return(double('VirtualAgentProxy', call: 'success'))
      expect(FederatedSearch::Datasource::Delete.new(datasource_id: datasource_id).call).to eq('success')
    end
  end
end
