# frozen_string_literal: true

require 'spec_helper'
RSpec.describe FederatedSearch::Datasource::Index do

  describe '#call' do
    it 'calls index api with valid values' do
      response_double = double('response', body: {})
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        request_method: :get,
        url: "#{ES_V2_CONFIG[:esv2_service_host]}/v1/federated/#{ES_V2_CONFIG[:product_name]}/#{@account.id}/datasources",
        headers: FederatedSearch::HEADERS,
        handler_type: :search
      ).and_return(double('VirtualAgentProxy', call: response_double))
      expect(FederatedSearch::Datasource::Index.new.call).to eq({})
    end
  end

end
