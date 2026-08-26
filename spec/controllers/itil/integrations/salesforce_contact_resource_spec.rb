# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::Salesforce::SalesforceContactResource, type: :service do
  let(:logger) { double('Logger', info: nil, error: nil) }
  let(:service) do
    double('Service', configs: { 'oauth_token' => 'fake_token', 'refresh_token' => 'fake_refresh_token' },
                      instance_url: 'https://example.com', logger: logger, user_agent: 'TestUserAgent')
  end
  let(:resource) { described_class.new(service) }

  describe '#find' do
    it 'finds a contact by query string' do
      query_string = "Email = 'test@example.com'"
      response_double = double('Response', status: 200, body: { records: [{ Id: '123', Name: 'John Doe' }] }.to_json,
                                           env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)

      expect(resource.find(query_string)).to eq({ 'records' => [{ 'Id' => '123', 'Name' => 'John Doe' }] })
    end
  end

  describe '#find_user' do
    it 'finds a user by query string' do
      query_string = "Username = 'test@example.com'"
      response_double = double('Response', status: 200, body: { records: [{ Id: '456' }] }.to_json,
                                           env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)
      expect(resource.find_user(query_string)).to eq({ 'records' => [{ 'Id' => '456' }] })
    end
  end

  describe '#create' do
    it 'creates a contact and returns it' do
      request_body = { Name: 'John Doe', Email: 'john.doe@example.com' }
      response_double = double('Response', status: 201,
                                           body: { Id: '789', Name: 'John Doe', Email: 'john.doe@example.com' }.to_json, env: { new_token: nil })
      allow(resource).to receive(:http_post).and_return(response_double)
      expect(resource.create(request_body)).to eq({ 'Id' => '789', 'Name' => 'John Doe',
                                                    'Email' => 'john.doe@example.com' })
    end
  end

  describe '#get_fields' do
    it 'retrieves and processes fields for Contact' do
      response_double = double('Response', status: 200,
                                           body: { fields: [{ name: 'Name', label: 'Name' }, { name: 'Email', label: 'Email' }] }.to_json, env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)
      expect(resource.get_fields).to eq({'Address' => 'Address', 'Account.Name' => 'Account Name', 'Name' => 'Name',
                                         'Email' => 'Email'})
    end
  end

  describe '#get_selected_fields' do
    it 'retrieves selected fields for a given email' do
      email = 'test@example.com'
      response_double = double('Response', status: 200,
                                           body: { records: [{ Id: '123', Name: 'John Doe', Email: 'test@example.com' }] }.to_json, env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)
      expect(resource.get_selected_fields('Name',
                                          email)).to eq({ 'records' => [{ 'Id' => '123', 'Name' => 'John Doe',
                                                                          'Email' => 'test@example.com' }] })
    end

    it 'returns an empty response if the email is blank' do
      email = ''
      expect(resource.get_selected_fields('Name', email)).to eq({ 'totalSize' => 0, 'done' => true, 'records' => [] })
    end
  end
end
