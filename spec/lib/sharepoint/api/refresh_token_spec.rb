# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Sharepoint::Api::RefreshToken do
  describe '#call' do
    it 'calls refresh token api with valid values' do
      dummy_code = '1234'
      response_double = double('response_double', body: { access_token: 'output-access-token' })
      allow(FederatedSearchProxy).to receive(:new).with(
        request_method: :post,
        url: 'https://login.microsoftonline.com/common/oauth2/v2.0/token',
        headers: {
          'Content-Type' => 'application/x-www-form-urlencoded',
        },
        body: {
          client_id: SHAREPOINT_CONFIG[:client_id],
          client_secret: SHAREPOINT_CONFIG[:client_secret],
          scope: URI::DEFAULT_PARSER.escape('https://graph.microsoft.com/.default offline_access'),
          redirect_uri: SHAREPOINT_CONFIG[:redirect_uri],
          grant_type: 'authorization_code',
          code: dummy_code
        },
        handler_type: :sharepoint
      ).and_return(double('FederatedSearchProxy', call: response_double))
      expect(Sharepoint::Api::RefreshToken.new(params: {code: dummy_code}).call['access_token']).to eq('output-access-token')
    end
  end
end
