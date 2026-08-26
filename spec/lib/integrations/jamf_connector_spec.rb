# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../components/cmdb/spec/helpers/cmdb/cmdb_test_helper.rb'
require_relative '../../../components/cmdb/spec/helpers/cmdb/product_helper.rb'

describe Integrations::JamfConnector do
  include JamfConnectorHelper
  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper

  before do
    @installed_app = double('InstalledApplication')
    allow(@installed_app).to receive(:account).and_return(@account)
    allow_any_instance_of(Integrations::JamfConnector).to receive(:get_jamf_response).and_return({ text: '{"computer": {}}' })
    allow_any_instance_of(JSON).to receive(:parse).and_return({})
  end

  it 'should not process payload when serial number is blank' do
    allow_any_instance_of(Integrations::JamfConnector).to receive(:generate_hash).and_return(jamf_discovery_payload)
    jamf_connector = Integrations::JamfConnector.new(@installed_app)
    error_message = "Serial Number is Blank for device. Name: #{jamf_discovery_payload['Device']['name']} Account_id: #{@account.id}"
    expect(Rails.logger).to receive(:error).with(error_message)
    jamf_connector.update_device('computers', { general: { name: jamf_discovery_payload['Device']['name'] }}.with_indifferent_access )
  end

  it 'should update asset and process payload when serial number is present' do
    allow_any_instance_of(Integrations::JamfConnector).to receive(:generate_hash).and_return(jamf_discovery_payload(serial_number: 'SERIAL001', asset_tag: 'test tag'))
    hardware_ci_type_id = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]].id
    level_field_attributes = { "serial_number_#{hardware_ci_type_id}" => 'SERIAL001' }
    asset = create_config_item(ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id, level_field_attributes: level_field_attributes)
    jamf_connector = Integrations::JamfConnector.new(@installed_app)
    jamf_connector.update_device('computers', {})
    expect(asset.reload.asset_tag).to eq('test tag')
  end

  it 'should create asset and process payload when no asset is matching with serial number' do
    allow_any_instance_of(Integrations::JamfConnector).to receive(:generate_hash).and_return(jamf_discovery_payload(serial_number: 'SERIAL001', name: 'FW-JAH-KASJDI12'))
    jamf_connector = Integrations::JamfConnector.new(@installed_app)
    jamf_connector.update_device('computers', {})
    asset_field = Cmdb::CiLevel_0Field.where('string_ci_02 = ?', 'SERIAL001').first
    asset = asset_field&.config_item
    expect(asset&.name).to eql('FW-JAH-KASJDI12')
  end

  it 'should create asset with source mapping' do
    allow_any_instance_of(Integrations::JamfConnector).to receive(:generate_hash).and_return(jamf_discovery_payload(serial_number: 'SERIAL001', name: 'FW-JAH-KASJDI12'))
    jamf_connector = Integrations::JamfConnector.new(@installed_app)
    jamf_connector.update_device('computers', {})
    asset_field = Cmdb::CiLevel_0Field.where('string_ci_02 = ?', 'SERIAL001').first
    asset = asset_field&.config_item
    expect(asset&.name).to eql('FW-JAH-KASJDI12')
    expect(asset&.author_type).to eql(Cmdb::CmdbHelper::JAMF_AUTHOR)
    expect(asset.sources.pluck(:name)).to eql(['Jamf Connector'])
  end

  context  'jamf bearer token' do

    before(:each) do
      allow(@installed_app).to receive(:configs).and_return({inputs: {'username' => 'test_user'}})
      allow(@installed_app).to receive(:configsdecrypt_password).and_return('test_password')
    end

    it 'should generate a new token if not available in redis' do
      BaseRedis.remove_key(bearer_token_redis_key(@account.id))
      allow_any_instance_of(Integrations::JamfConnector).to receive(:get_jamf_response).with('fetch_bearer_token', :fetch_bearer_token, {username: 'test_user', password: 'test_password'}).and_return(bearer_token_response)
      jamf_connector = Integrations::JamfConnector.new(@installed_app)

      jamf_connector.send(:get_bearer_token)

      expected_bearer_token = JSON.parse(bearer_token_response[:text])['token']
      expect(BaseRedis.key_exists?(bearer_token_redis_key(@account.id))).to be_truthy
      expect(BaseRedis.get_key(bearer_token_redis_key(@account.id))).to be_eql(expected_bearer_token)
    end

    it 'should get bearer token from redis if available' do
      BaseRedis.set_key(bearer_token_redis_key(@account.id), JSON.parse(bearer_token_response[:text])['token'])
      jamf_connector = Integrations::JamfConnector.new(@installed_app)
      expect_any_instance_of(Integrations::JamfConnector).not_to receive(:generate_bearer_token)

      actual_token = jamf_connector.send(:get_bearer_token)

      expected_bearer_token = JSON.parse(bearer_token_response[:text])['token']
      expect(actual_token).to be_eql(expected_bearer_token)
    end

    it 'should log error when exception raises in generating bearer_token' do
      BaseRedis.remove_key(bearer_token_redis_key(@account.id))
      jamf_connector = Integrations::JamfConnector.new(@installed_app)
      allow_any_instance_of(Integrations::JamfConnector).to receive(:get_jamf_response).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Error while generating bearer token for account/)
      jamf_connector.send(:get_bearer_token)
    end

  end
end
