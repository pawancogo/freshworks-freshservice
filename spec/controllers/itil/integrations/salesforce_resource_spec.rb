# frozen_string_literal: false

require 'spec_helper'
require 'faraday'
require 'faraday_middleware'
require 'oauth2'

RSpec.describe IntegrationServices::Services::Salesforce::SalesforceResource, type: :service do
  let(:logger) { double('Logger', info: nil, error: nil) }
  let(:service) do
    double('Service', configs: { 'oauth_token' => 'fake_token', 'refresh_token' => 'fake_refresh_token' },
                      instance_url: 'https://example.com', logger: logger, user_agent: 'TestUserAgent')
  end
  let(:resource) { described_class.new(service) }

  describe '#faraday_builder' do
    it 'sets up the faraday connection with appropriate headers and middleware' do
      builder = double('Faraday::Connection')
      headers = {}
      allow(builder).to receive(:headers).and_return(headers)
      allow(builder).to receive(:use)

      resource.faraday_builder(builder)

      expect(headers['Authorization']).to eq('OAuth fake_token')
      expect(headers['User-Agent']).to eq('TestUserAgent')
      expect(headers['Content-Type']).to eq('application/json')
      expect(builder).to have_received(:use).with(FaradayMiddleware::FollowRedirects, limit: 3)
      expect(builder).to have_received(:use).with(FaradayMiddleware::Oauth2Refresh,
                                                  hash_including(:oauth2_access_token, :limit))
    end
  end

  describe '#get_access_token_object' do
    it 'returns an OAuth2::AccessToken object' do
      allow(Integrations).to receive(:OAUTH_OPTIONS_HASH).and_return({ 'salesforce' => { site: 'https://example.com',
                                                                                         authorize_url: 'https://example.com/oauth/authorize', token_url: 'https://example.com/oauth/token' } })
      allow(Integrations).to receive(:OAUTH_CONFIG_HASH).and_return({ 'salesforce' => {
                                                                      'consumer_token' => 'fake_consumer_token', 'consumer_secret' => 'fake_consumer_secret'
                                                                    } })

      access_token = resource.get_access_token_object

      expect(access_token).to be_an_instance_of(OAuth2::AccessToken)
      expect(access_token.token).to eq('fake_token')
    end
  end

  describe '#format_fields_block' do
    it 'returns a lambda that formats fields hash' do
      allow(CGI).to receive(:escapeHTML).and_return('Label')
      fields_hash = { 'fields' => [
        { 'name' => 'Name', 'label' => 'Label' },
        { 'name' => 'Address', 'label' => '<script>Address</script>' }
      ] }
      block = resource.format_fields_block
      result = block.call(fields_hash)

      expect(result).to eq({'Address' => 'Label', 'Name' => 'Label'})
    end
  end

  describe '#format_selected_fields' do
    it 'formats and returns selected fields' do
      fields = +'Name,Address'
      address_fields = [+'Street', +'City']

      result = resource.format_selected_fields(fields, address_fields)

      expect(result).to eq('Name,Street,City,Id')
    end
  end

  describe '#process_response' do
    let(:response) { double('Response', status: 200, body: '{}', env: {}) }

    it 'yields the parsed response if status is in success codes' do
      expect { |b| resource.process_response(response, 200, &b) }.to yield_with_args({})
    end

    it 'yields the parsed response if status is in success codes with new token' do
      allow(service).to receive(:update_configs).and_return(true)
      response.env[:new_token] = 'new_token'
      expect { |b| resource.process_response(response, 200, &b) }.to yield_with_args({})
    end

    it 'raises RemoteError for 4xx status codes' do
      allow(response).to receive(:status).and_return(404)
      allow(response).to receive(:body).and_return('[{"message":"Not found"}]')
      response.env[:new_token] = nil

      expect do
        resource.process_response(response,
                                  200)
      end.to raise_error(IntegrationServices::Services::Salesforce::SalesforceResource::RemoteError, /Not found/)
    end

    it 'raises RemoteError for other status codes' do
      allow(response).to receive(:status).and_return(500)
      allow(response).to receive(:body).and_return('{"error":"Server error"}')

      expect do
        resource.process_response(response,
                                  200)
      end.to raise_error(IntegrationServices::Services::Salesforce::SalesforceResource::RemoteError, /Unhandled error/)
    end
  end

  describe '#escape_reserved_chars' do
    it 'escapes reserved characters in a string' do
      element = +"O'Reilly\\Book"
      result = resource.escape_reserved_chars(element)

      expect(result).to eq("O\\'Reilly\\\\Book")
    end
  end

  describe '#salesforce_rest_url' do
    it 'returns the Salesforce REST URL' do
      expect(resource.salesforce_rest_url).to eq('https://example.com/services/data/v35.0')
    end
  end

  describe '#salesforce_old_rest_url' do
    it 'returns the old Salesforce REST URL' do
      expect(resource.salesforce_old_rest_url).to eq('https://example.com/services/data/v35.0')
    end
  end
end
