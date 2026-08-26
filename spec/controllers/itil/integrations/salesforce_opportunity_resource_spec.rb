# frozen_string_literal: true

require 'spec_helper'
require 'faraday'
require 'faraday_middleware'
require 'oauth2'

RSpec.describe IntegrationServices::Services::Salesforce::SalesforceOpportunityResource, type: :model do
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
    it 'creates an Opportunity and returns it' do
      request_body = { name: 'New Opportunity', amount: 1000 }
      response_double = double('Response', status: 201, body: '{"name":"New Opportunity","amount":1000}',
                                           env: { new_token: nil })
      expected_url = 'https://example.com/services/data/v35.0/sobjects/Opportunity'
      expect(resource).to receive(:http_post).with(expected_url, request_body.to_json).and_return(response_double)
      opportunity = resource.create(request_body)
      expect(opportunity).to eq({ 'name' => 'New Opportunity', 'amount' => 1000 })
    end
  end

  describe '#get_fields' do
    it 'retrieves and processes fields for Opportunity' do
      response_double = double('Response', status: 200,
                                           body: '{"fields": [{"name": "Name", "label": "Opportunity Name"}]}', env: { new_token: nil })
      expected_url = 'https://example.com/services/data/v35.0/sobjects/Opportunity/describe'
      expect(resource).to receive(:http_get).with(expected_url).and_return(response_double)
      fields = resource.get_fields
      expect(fields).to eq({ 'Name' => 'Opportunity Name' })
    end
  end

  describe '#get_selected_fields' do
    it 'formats and retrieves selected fields for a given email' do
      response_double = double('Response', status: 200, body: '{"totalSize": 0, "done": true, "records": []}',
                                           env: { new_token: nil })
      expect(resource).to receive(:http_get).twice.and_return(response_double)
      fields = resource.get_selected_fields('Name,StageName,Amount', { account_id: 'test_account_id' })
      expect(fields).to eq({ 'totalSize' => 0, 'done' => true, 'records' => [] })
    end
  end

  describe '#format_fields_block' do
    it 'returns a lambda that formats fields hash' do
      fields_hash = { 'fields' => [{ 'name' => 'Name', 'label' => 'Opportunity Name' }] }
      block = resource.format_fields_block
      result = block.call(fields_hash)
      expect(result).to eq({ 'Name' => 'Opportunity Name' })
    end
  end

  describe '#stage_name_picklist_values' do
    it 'returns the picklist values for StageName field' do
      stage_field_with_picklist = { 'picklistValues' => [{ 'label' => 'Prospecting', 'value' => 'Prospecting' },
                                                         { 'label' => 'Qualification', 'value' => 'Qualification' }] }
      allow(resource).to receive(:get_fields).with(['StageName']).and_return(stage_field_with_picklist)
      picklist_values = resource.stage_name_picklist_values
      expect(picklist_values).to eq([%w[Prospecting Prospecting], %w[Qualification Qualification]])
    end
  end
end
