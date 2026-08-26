# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::Salesforce::SalesforceCustomObjectResource, type: :service do
  let(:logger) { double('Logger', info: nil, error: nil) }
  let(:service) do
    double('Service', configs: { 'oauth_token' => 'fake_token', 'refresh_token' => 'fake_refresh_token' },
                      instance_url: 'https://example.com', logger: logger, user_agent: 'TestUserAgent')
  end
  let(:resource) { described_class.new(service) }

  describe '#find' do
    it 'finds a custom object by ticket_id' do
      ticket_id = '12345'
      response_double = double('Response', status: 200, body: { records: [{ Id: '123' }] }.to_json,
                                           env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)

      expect(resource.find(ticket_id)).to eq({ 'records' => [{ 'Id' => '123' }] })
    end
  end

  describe '#create' do
    it 'creates a custom object and returns it' do
      request_body = { Name: 'Test Object' }
      response_double = double('Response', status: 201, body: { Id: '789', Name: 'Test Object' }.to_json,
                                           env: { new_token: nil })
      allow(resource).to receive(:http_post).and_return(response_double)

      expect(resource.create(request_body)).to eq({ 'Id' => '789', 'Name' => 'Test Object' })
    end
  end

  describe '#update' do
    it 'updates a custom object and returns it' do
      request_body = { Name: 'Updated Object' }
      object_id = '789'
      response_double = double('Response', status: 204, body: {}.to_json, env: { new_token: nil })
      allow(resource).to receive(:http_patch).and_return(response_double)

      expect(resource.update(request_body, object_id)).to eq({})
    end
  end

  describe '#check_fields_synced?' do
    it 'checks if fields are synced for the custom object' do
      fields = 'Id, Name'
      response_double = double('Response', status: 200,
                                           body: { records: [{ Id: '123', Name: 'Test Object' }] }.to_json, env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)

      expect(resource.check_fields_synced?(fields)).to be true
    end

    it 'returns false if fields are not synced' do
      fields = 'Id, Name'
      response_double = double('Response', status: 404, body: {}.to_json, env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)

      expect(resource.check_fields_synced?(fields)).to be false
    end
  end

  describe '#process_response' do
    it 'updates oauth token if new token is present in response env' do
      response_double = double('Response', status: 200, body: { Id: '123' }.to_json,
                                           env: { new_token: 'new_fake_token' })
      allow(resource).to receive(:parse).and_return({ 'Id' => '123' })
      expect(service).to receive(:update_configs).with([{ key: 'oauth_token', value: 'new_fake_token' }])
      expect(resource).to receive(:http_reset)

      expect do |block|
        resource.send(:process_response, response_double, 200, &block)
      end.to yield_with_args({ 'Id' => '123' })
    end

    it 'deactivates ticket sync if object type is not supported' do
      allow(resource).to receive(:parse).and_return([{ 'message' => "Object type 'Freshservice__Freshdesk_Ticket_Object__c' is not supported." }])
      expect(service).to receive(:deactivate_ticket_sync!)
      response_double = double('Response', status: 400,
                                           body: [{ 'message' => "Object type 'Freshservice__Freshdesk_Ticket_Object__c' is not supported." }].to_json, env: {})
      allow(resource).to receive(:parse).and_return([{ 'message' => "Object type 'Freshservice__Freshdesk_Ticket_Object__c' is not supported." }])
      resource.send(:process_response, response_double, 200)
    end

    it 'raises RemoteError for 4xx status codes' do
      response_double = double('Response', status: 404, body: [{ 'message' => 'Not Found' }].to_json, env: {})
      allow(resource).to receive(:parse).and_return([{ 'message' => 'Not Found' }])
      expect do
        resource.send(:process_response, response_double,
                      200)
      end.to raise_error(IntegrationServices::Services::Salesforce::SalesforceResource::RemoteError,
                         'Error message: Not Found')
    end

    it 'raises RemoteError for unhandled errors' do
      response_double = double('Response', status: 500, body: 'Internal Server Error', env: {})
      allow(resource).to receive(:parse).and_return('Internal Server Error')
      expect do
        resource.send(:process_response, response_double,
                      200)
      end.to raise_error(IntegrationServices::Services::Salesforce::SalesforceResource::RemoteError,
                         'Unhandled error: STATUS=500 BODY=Internal Server Error')
    end
  end
end
