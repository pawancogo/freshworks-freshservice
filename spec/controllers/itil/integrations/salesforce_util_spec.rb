# frozen_string_literal: true

require 'spec_helper'
require 'integrations/salesforce_util'

RSpec.describe Integrations::SalesforceUtil do
  let(:dummy_class) { Class.new { extend Integrations::SalesforceUtil } }
  let(:oauth_token) { 'fake_token' }
  let(:instance_url) { 'https://example.com' }
  let(:contact_fields_response) { { "fields": [{ "name": 'Name', "label": 'Contact Name' }] }.to_json }
  let(:lead_fields_response) { { "fields": [{ "name": 'CompanyName', "label": 'Company Name' }] }.to_json }
  let(:account_fields_response) { { "fields": [{ "name": 'AccountName', "label": 'Account Name' }] }.to_json }

  describe '#fetch_sf_contact_fields' do
    it 'fetches Salesforce contact fields' do
      allow(dummy_class).to receive(:get_object_metadata).with(:Contact, oauth_token,
                                                               instance_url).and_return(contact_fields_response)
      expect(dummy_class.fetch_sf_contact_fields(oauth_token,
                                                 instance_url)).to eq({ "fields": [{ "name": 'Name',
                                                                                     "label": 'Contact Name' }] }.to_json)
    end
  end

  describe '#fetch_sf_lead_fields' do
    it 'fetches Salesforce lead fields' do
      allow(dummy_class).to receive(:get_object_metadata).with(:Lead, oauth_token,
                                                               instance_url).and_return(lead_fields_response)
      expect(dummy_class.fetch_sf_lead_fields(oauth_token,
                                              instance_url)).to eq({ "fields": [{ "name": 'CompanyName',
                                                                                  "label": 'Company Name' }] }.to_json)
    end
  end

  describe '#fetch_sf_account_fields' do
    it 'fetches Salesforce account fields' do
      allow(dummy_class).to receive(:get_object_metadata).with(:Account, oauth_token,
                                                               instance_url).and_return(account_fields_response)
      expect(dummy_class.fetch_sf_account_fields(oauth_token,
                                                 instance_url)).to eq({ "fields": [{ "name": 'AccountName',
                                                                                     "label": 'Account Name' }] }.to_json)
    end
  end
end
