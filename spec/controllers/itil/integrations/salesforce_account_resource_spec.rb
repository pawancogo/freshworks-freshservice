# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::Salesforce::SalesforceAccountResource, type: :service do
  let(:logger) { double('Logger', info: nil, error: nil) }
  let(:service) do
    double('Service', configs: { 'oauth_token' => 'fake_token', 'refresh_token' => 'fake_refresh_token' },
                      instance_url: 'https://example.com', logger: logger, user_agent: 'TestUserAgent', payload: {ticket_id: '123'})
  end
  let(:resource) { described_class.new(service) }
  let(:integrated_resource) { double('IntegratedResource', remote_integratable_id: '123') }

  before do
    allow(service).to receive(:installed_app).and_return(double('InstalledApp',
                                                                integrated_resources: integrated_resource))
    allow(integrated_resource).to receive(:find_by).and_return(integrated_resource)
  end

  describe '#create' do
    it 'creates an Account and returns it' do
      request_body = { name: 'Test Account' }
      response_double = double('Response', status: 201, body: { id: '123', name: 'Test Account' }.to_json,
                                           env: { new_token: nil })
      allow(resource).to receive(:http_post).and_return(response_double)

      expect(resource.create(request_body)).to eq({ 'id' => '123', 'name' => 'Test Account' })
    end
  end

  describe '#find' do
    it 'finds an Account by company name' do
      fd_comp_name = 'Test Company'
      response_double = double('Response', status: 200, body: { id: '123', name: 'Test Company' }.to_json,
                                           env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)

      expect(resource.find(fd_comp_name)).to eq({ 'id' => '123', 'name' => 'Test Company' })
    end
  end

  describe '#get_fields' do
    it 'retrieves and processes fields for Account' do
      response_double = double('Response', status: 200, body: { fields: [{ name: 'Name', label: 'Name' }] }.to_json,
                                           env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)

      expect(resource.get_fields).to eq({'Address' => 'Address', 'Name' => 'Name'})
    end
  end

  describe '#get_selected_fields' do
    it 'retrieves selected fields for a given company' do
      value = { company: 'Test Company', email: nil }
      response_double = double('Response', status: 200,
                                           body: { records: [{ id: '123', name: 'Test Company' }] }.to_json, env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)

      expect(resource.get_selected_fields('Name',
                                          value)).to eq({'records' => [{'id' => '123', 'name' => 'Test Company'}]})
    end

    it 'retrieves selected fields for a given email' do
      value = { company: '', email: 'sample@email.com' }
      response_double = double('Response', status: 200,
                                           body: { records: [{ id: '123', name: 'sample@email.com' }] }.to_json, env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)

      expect(resource.get_selected_fields('Name',
                                          value)).to eq({'records' => [{'id' => '123', 'name' => 'sample@email.com'}]})
    end

    it 'retrieves selected fields for a given company or email as blank' do
      value = { company: '', email: '' }
      response_double = double('Response', status: 200,
                                           body: { records: [{ id: '123', name: 'Test Company' }] }.to_json, env: { new_token: nil })
      allow(resource).to receive(:http_get).and_return(response_double)

      expect(resource.get_selected_fields('Name',
                                          value)).to eq({'done' => true, 'records' => [], 'totalSize' => 0})
    end
  end
end
