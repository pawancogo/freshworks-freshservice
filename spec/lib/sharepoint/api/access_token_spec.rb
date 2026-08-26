# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Sharepoint::Api::AccessToken do
  DUMMY_TENANT_ID = 'a57f956d-cc76-43f0-a0e6-3b73248dd684'
  describe '#call' do
    it 'calls oauth token api with valid headers and parameters' do
      response_double = double('response_double', body: { access_token: 'output-access-token' })
      allow(FederatedSearchProxy).to receive(:new).with(
        request_method: :post,
        url: "https://login.microsoftonline.com/#{DUMMY_TENANT_ID}/oauth2/v2.0/token",
        headers: {
          'Content-Type' => 'application/x-www-form-urlencoded',
        },
        body: {
          client_id: SHAREPOINT_CONFIG[:client_id],
          client_secret: SHAREPOINT_CONFIG[:client_secret],
          scope: URI::DEFAULT_PARSER.escape('https://graph.microsoft.com/.default'),
          grant_type: 'client_credentials'
        },
        handler_type: :sharepoint
      ).and_return(double('FederatedSearchProxy', call: response_double))
      expect(Sharepoint::Api::AccessToken.new(tenant_id: DUMMY_TENANT_ID).call).to eq('output-access-token')
    end
  end
end
