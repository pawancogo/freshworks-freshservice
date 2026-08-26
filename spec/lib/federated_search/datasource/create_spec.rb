# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FederatedSearch::Datasource::Create do
  describe '#call' do
    it 'calls create api with valid values' do
      input_params = {
        type: 'sharepoint',
        config: {
          domain: 'suryadavinci',
          tenant_id: '1234',
          client_id: SHAREPOINT_CONFIG[:client_id],
          client_secret: SHAREPOINT_CONFIG[:client_secret]
        }
      }
      allow(FederatedSearchProxy).to receive(:new).with(
        request_method: :post,
        url: "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources",
        headers: FederatedSearch::HEADERS,
        body: input_params,
        handler_type: :search
      ).and_return(double('VirtualAgentProxy', call: 'success'))
      expect(FederatedSearch::Datasource::Create.new(params: input_params).call).to eq('success')
    end
  end
end
