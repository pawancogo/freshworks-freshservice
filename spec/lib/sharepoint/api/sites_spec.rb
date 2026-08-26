# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Sharepoint::Api::Sites do
  DUMMY_TENANT_ID = 'a57f956d-cc76-43f0-a0e6-3b73248dd684'
  describe '#call' do
    it 'calls sites api with valid headers and parameters' do
      dummy_access_token = '1234'
      allow(Sharepoint::Api::AccessToken).to receive(:new).with(
        tenant_id: DUMMY_TENANT_ID
      ).and_return(
        double('access_token', call: dummy_access_token)
      )
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        request_method: :get,
        url: 'https://graph.microsoft.com/v1.0/sites',
        headers: {
          'Content-Type' => 'application/json',
          'Authorization' => "Bearer #{dummy_access_token}"
        },
        handler_type: :sharepoint
      ).and_return(double('VirtualAgentProxy', call: double('sites', body: {})))
      expect(Sharepoint::Api::Sites.new(tenant_id: DUMMY_TENANT_ID).call).to eq({})
    end
  end
end
