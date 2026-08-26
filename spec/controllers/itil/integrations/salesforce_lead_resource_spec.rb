# frozen_string_literal: true

require 'spec_helper'
require 'faraday'
require 'faraday_middleware'
require 'oauth2'

RSpec.describe IntegrationServices::Services::Salesforce::SalesforceLeadResource, type: :service do
  let(:logger) { double('Logger', info: nil, error: nil) }
  let(:service) do
    double('Service', configs: { 'oauth_token' => 'fake_token', 'refresh_token' => 'fake_refresh_token' },
                      instance_url: 'https://example.com', logger: logger, user_agent: 'TestUserAgent')
  end
  let(:resource) { described_class.new(service) }

  describe '#get_fields' do
    it 'retrieves and processes fields for Lead' do
      response_double = double('Response', status: 200, body: '{}', env: { new_token: nil }) # Stubbing the response object
      allow(resource).to receive(:http_get).and_return(response_double)
      expect { resource.get_fields }.not_to raise_error
    end
  end

  describe '#get_selected_fields' do
    it 'formats and retrieves selected fields for given email' do
      expected_url = "https://example.com/services/data/v35.0/query?q=SELECT%20Name%2CStreet%2CCity%2CState%2CCountry%2CPostalCode%2CId%20FROM%20Lead%20WHERE%20Email%20%3D%20'test%40example.com'%20AND%20IsConverted%20%3D%20false"
      response_double = double('Response', status: 200, body: '{}', env: { new_token: nil }) # Stubbing the response object
      allow(resource).to receive(:http_get).with(expected_url).and_return(response_double) # Stubbing the http_get method
      expect do
        resource.get_selected_fields('Name,Street,City,State,Country,PostalCode,Id', 'test@example.com')
      end.not_to raise_error
    end
  end
end
