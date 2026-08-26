# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FederatedSearch::Datasource::Update do

  describe '#call' do
    it 'calls create api with valid values' do
      update_body = {
        params: {
          allowed_list: "https://suryadavinci.sharepoint.com/sites/site1\",\"https://suryadavinci.sharepoint.com/sites/site2"
        }
      }
      datasource_id = 1
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        request_method: :put,
        url: "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources/#{datasource_id}",
        headers: FederatedSearch::HEADERS,
        body: update_body,
        handler_type: :search
      ).and_return(double('VirtualAgentProxy', call: 'success'))
      expect(FederatedSearch::Datasource::Update.new(params: {
          datasource_id: datasource_id,
          body: update_body
        }).call).to eq('success')
    end
  end

end


