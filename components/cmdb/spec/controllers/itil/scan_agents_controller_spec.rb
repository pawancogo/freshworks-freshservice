# frozen_string_literal: true

require_relative '../../spec_helper'

describe Itil::ScanAgentsController do
  include ActiveSupport::Testing::TimeHelpers
  include Cmdb::SAMHelper
  include Redis::RedisKeys
  include Itil::ServiceAuth
  include Redis::OthersRedis
  include Cmdb::SoftwareUsageHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Cmdb::RedisClearHelper
  include Cmdb::DiscoveryHelper
  include WorkspacesHelper

  describe 'Scan Agent' do

    before_all do
      @scan_agent = create_scan_agent
    end

    before do
      remove_total_asset_key(@account)
      @account.reload
      @scan_agent.reload
      Itil::ScanAgentDataTrend.where(scan_agent_id: @scan_agent.id).delete_all
      @request.headers['RegistrationKey'] = @account.registration_key(:agent)
      @request.headers['HTTP_USER_AGENT'] = Cmdb::DiscoveryHelper::SCAN_AGENT_USER_AGENT
      S3Helper.enable_s3_stubs
      CloudAdapter::Storage.store(
        'linux-agent/linux-agent-manifest.json',
        { ProductName: 'FreshService Linux Agent', ProductVersion: '5.0.0', AvailableTo: '*' }.to_json,
        Cmdb::ProbeDetails::BUCKET
      )
      CloudAdapter::Storage.store(
        'linux-agent/FreshService-Linux-Agent-5.0.0.tar.gz',
        'linux agent installer fixture',
        Cmdb::ProbeDetails::BUCKET
      )
    end

    describe '#register' do
      s_no = Time.zone.now.strftime('%Y%m%d%H%M')
      it 'should register new agent' do
        post :register, params: {'serial_number' => s_no, 'version' => '2.0.0', 'type' => 'mac', 'scan_agent' => {'serial_number' => s_no, 'version' => '2.0.0'}}
        expect(response).to be_successful
        new_scan_agent = @account.scan_agents.find_by(serial_number: s_no)
        JSON.parse(response.body)['success'].should be_eql true
        response.headers['AccessKey'].should be_eql new_scan_agent.access_key
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: new_scan_agent.id)
        expect(trend.version).to be_eql('2.0.0')
        new_scan_agent.destroy
      end

      it 'when agent secret is rotated' do
        new_reg_secret = SecureRandom.uuid
        @account.service_authentications.find_by(service_type: 'agent').update(secret: new_reg_secret)
        request.headers['RegistrationKey'] = @account.registration_key(:agent) # Setting new registration key with rotated secret
        s_no = Time.zone.now.strftime('%Y%m%d%H%M')
        post :register, params: { 'serial_number' => s_no, 'version' => '4.0.0', 'type' => 'mac', 'scan_agent' => { 'serial_number' => s_no, 'version' => '4.0.0' } }
        expect(response).to be_successful
        new_scan_agent = @account.scan_agents.find_by(serial_number: s_no)
        JSON.parse(response.body)['success'].should be_eql true
        response.headers['AccessKey'].should be_eql new_scan_agent.access_key
        (JWT.decode(@account.registration_key(:agent), new_reg_secret) rescue nil).should_not be_nil # Shouldn't result in decode error
        new_scan_agent.destroy
      end

      it 'should fail due to invalid registration_key' do
        @request.headers['RegistrationKey'] = 'invalid.registration.key'
        post :register, params: {'serial_number' => s_no, 'version' => '2.0.0', 'type' => 'mac', 'scan_agent' => {'serial_number' => s_no, 'version' => '2.0.0'}}
        expect(response).to be_successful
        response.body.should be_blank
      end

      it 'should fail when registration key with invalidated secret is passed' do
        new_reg_secret = SecureRandom.uuid
        @account.service_authentications.find_by(service_type: 'agent').update(secret: new_reg_secret)
        post :register, params: { 'serial_number' => s_no, 'version' => '4.0.0', 'type' => 'mac', 'scan_agent' => { 'serial_number' => s_no, 'version' => '4.0.0' } }
        expect(response).to be_successful
        JSON.parse(response.body).should be_nil
        trend_count = Itil::ScanAgentDataTrend.count
        expect(trend_count).to be_eql(0)
      end

      it 'should fail when keys are nil' do
        @request.headers['RegistrationKey'] = nil
        post :register, params: {'serial_number' => s_no, 'version' => '2.0.0', 'type' => 'mac', 'scan_agent' => {'serial_number' => s_no, 'version' => '2.0.0'}}
        response.body.should be_blank
      end

      it 'should not register if invalid os type is passed' do
        post :register, params: {'serial_number' => Time.zone.now.strftime('%Y%m%d%H%M'), 'version' => '2.0.0', 'type' => 'mac1', 'scan_agent' => {'serial_number' => s_no, 'version' => '2.0.0'}}

        response.body.should be_blank
      end

      it 'should not register if os type key is not passed' do
        post :register, params: {'serial_number' => Time.zone.now.strftime('%Y%m%d%H%M'), 'version' => '2.0.0', 'scan_agent' => {'serial_number' => s_no, 'version' => '2.0.0'}}

        response.body.should be_blank
      end

      context '#service authentication secret' do

        before_all do
          @account.reload
          @account.service_authentications.create(service_type: 'agent', secret: SecureRandom.uuid) if @account.service_authentications.find_by(service_type: 'agent').blank?
          @account.enable_discovery_registration_secret_v2!
        end

        it 'should register using secret from service auth table when discovery_registration_secret_v2 is enabled' do
          request.headers['RegistrationKey'] = @account.registration_key(:agent, 'windows')
          s_no = Time.zone.now.strftime('%Y%m%d%H%M')
          post :register, params: { serial_number: s_no, version: '3.2.0', type: 'windows', scan_agent: { serial_number: s_no, version: '3.2.0' } }.with_indifferent_access
          expect(response).to be_successful
          new_scan_agent = @account.scan_agents.find_by(serial_number: s_no)
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(response.headers['AccessKey']).to be_eql new_scan_agent.access_key
        end

        it 'should not register using secret from service auth table when discovery_registration_secret_v2 is enabled and registration key is incorrect' do
          request.headers['RegistrationKey'] = 'eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJwb3J0YWxfdXJsIjoiaHR0cHM6Ly9kaXNjb3ZlcnktdXMuZnJlc2hnZW5pZS5jb20iLCJhY2NvdW50X2Z1bGxfZG9tYWluIjoiaHR0cHM6Ly9sb2NhbGhvc3QuZnJlc2hnZW5pZS5jb20iLCJhY2NvdW50X2lkIjoxfQ.-sryenbkf4ZLqaeJxXlVssdsdsdvszctyNZ3u7Dj3YEMmYhFPODc'
          s_no = Time.zone.now.strftime('%Y%m%d%H%M')
          post :register, params: { serial_number: s_no, version: '3.2.0', type: 'windows', scan_agent: { serial_number: s_no, version: '3.2.0' } }.with_indifferent_access
          expect(response).to be_successful
          expect(JSON.parse(response.body)).to be_nil
        end
      end

      context 'itam advanced plan' do
        before(:each) do
          @account.reload
          @account.enable_itam_advanced!
        end

        after(:each) do
          @account.clear_itam_advanced!
        end

        it 'should not register when plan is in advanced itam' do
          request.headers['RegistrationKey'] = @account.registration_key(:agent, 'windows')
          s_no = Time.zone.now.strftime('%Y%m%d%H%M')
          post :register, params: { serial_number: s_no, version: '3.2.0', type: 'windows', scan_agent: { serial_number: s_no, version: '3.2.0' } }.with_indifferent_access
          expect(response).to be_successful
          response_body = JSON.parse(response.body)
          expect(response_body).not_to be_nil
          expect(response_body['success']).to be_eql false
          expect(response_body['message']).to be_eql 'ITAM basic features are not accessible when ITAM advanced mode is enabled'
          expect(response_body['uninstall']).to be_eql true
        end
      end

      it 'should throw feature missing response when cmdb feature is not present' do
        @account.features.cmdb.destroy
        s_no = Time.zone.now.strftime('%Y%m%d%H%M')
        post :register, params: { serial_number: s_no, version: '5.1.0', type: 'mac', scan_agent: { serial_number: s_no, version: '2.0.0' } }
        expect(response).to be_successful
        expect(JSON.parse(response.body)['requires_feature']).to be_eql false
        trend_count = Itil::ScanAgentDataTrend.count
        expect(trend_count).to be_eql(0)
      ensure
        @account.features.cmdb.create
      end

      context '#old_agent' do
        it 'should not mark the old agent as uninstalled in case if re-registering from same machine - setting HTTP_AGENTACCESSKEY' do
          old_scan_agent = create_scan_agent
          @request.headers['HTTP_AGENTACCESSKEY'] = old_scan_agent.single_access_token
          post :register, params: {'serial_number' => s_no, 'version' => '2.0.0', 'type' => 'mac', 'scan_agent' => {'serial_number' => s_no, 'version' => '2.0.0'}}
          expect(response).to be_successful
          JSON.parse(response.body)['success'].should be_eql true
          old_scan_agent.reload
          old_scan_agent.uninstalled.should be_eql false
          old_scan_agent.config_item_id.should_not be_nil
        end

        it 'should mark the old agent as uninstalled in case if re-registering from same machine - setting AgentIdentifier' do
          old_scan_agent = create_scan_agent
          @request.headers['AgentIdentifier'] = old_scan_agent.access_key
          post :register, params: {'serial_number' => s_no, 'version' => '2.0.0', 'type' => 'mac', 'scan_agent' => {'serial_number' => s_no, 'version' => '2.0.0'}}
          expect(response).to be_successful
          JSON.parse(response.body)['success'].should be_eql true
          old_scan_agent.reload
          old_scan_agent.uninstalled.should be_eql true
          old_scan_agent.config_item_id.should be_nil
          old_scan_agent.status = Itil::ScanAgent::STATUS_CODES[:uninstalled_successfully]
          old_scan_agent.destroy
        end

        it "should mark the agents with same serial number's config_item_id as null while register from a machine with serial number " do
          old_scan_agent = create_scan_agent
          post :register, params: {'serial_number' => old_scan_agent.serial_number, 'version' => '2.0.0', 'type' => 'mac', 'scan_agent' => {'serial_number' => old_scan_agent.serial_number, 'version' => '2.0.0'}}
          expect(response).to be_successful
          JSON.parse(response.body)['success'].should be_eql true
          old_scan_agent.reload
          old_scan_agent.config_item_id.should be_nil
          old_scan_agent.destroy
        end
      end

      context 'registration key regeneration' do

        before_all do
          @registration_key_before_regenerate = @account.registration_key(:agent, 'windows')
        end

        before(:each) do
          @account.account_additional_settings.update_additional_settings({ "#{Cmdb::Discovery::Constants::REG_TOKEN_REGENERATED_EPOCH_KEYS_IN_ACCOUNT_ADDITIONAL_SETTINGS[:windows_agent]}": Time.now.utc.to_i})
          @account.clear_account_additional_settings_from_cache
        end

        it 'should register windows agent with regenerated registration key' do
          request.headers['RegistrationKey'] = @account.registration_key(:agent, 'windows')
          s_no = Time.zone.now.strftime('%Y%m%d%H%M')

          post :register, params: {'serial_number' => s_no, 'version' => '5.0.0', 'type' => 'windows', 'scan_agent' => {'serial_number' => s_no, 'version' => '5.0.0'}}

          response.should be_successful
          new_scan_agent = @account.scan_agents.find_by(serial_number: s_no)
          JSON.parse(response.body)['success'].should be_eql true
          response.headers['AccessKey'].should be_eql new_scan_agent.access_key
        end

        it 'should register non windows agent with valid registration key' do
          request.headers['RegistrationKey'] = @account.registration_key(:agent, 'linux')
          s_no = Time.zone.now.strftime('%Y%m%d%H%M')

          post :register, params: {'serial_number' => s_no, 'version' => '5.0.0', 'type' => 'mac', 'scan_agent' => {'serial_number' => s_no, 'version' => '5.0.0'}}

          response.should be_successful
          new_scan_agent = @account.scan_agents.find_by(serial_number: s_no)
          JSON.parse(response.body)['success'].should be_eql true
          response.headers['AccessKey'].should be_eql new_scan_agent.access_key
        end

        it 'should not register windows agent with old registration_key if registration key is regenerated' do
          request.headers['RegistrationKey'] = @registration_key_before_regenerate

          post :register, params: {'serial_number' => Time.zone.now.strftime('%Y%m%d%H%M'), 'version' => '5.0.0', 'type' => 'windows', 'scan_agent' => {'serial_number' => s_no, 'version' => '5.0.0'}}

          response.should be_successful
          JSON.parse(response.body).should be_nil
        end

        it 'should not register the windows agent with registration_key generated with v1 secret and registration key is regenerated' do
          payload = {
            portal_url: "https://discovery-#{CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]}.#{AppConfig[:base_domain][Rails.env]}",
            account_full_domain: "https://#{@account.full_domain}",
            account_id: @account.id
          }
          registration_key = JWT.encode(payload, @account.registration_key_secret(:agent))
          request.headers['RegistrationKey'] = registration_key
          allow_any_instance_of(Account).to receive(:discovery_registration_secret_v2?).and_return(false)

          post :register, params: {'serial_number' => Time.zone.now.strftime('%Y%m%d%H%M'), 'version' => '5.0.0', 'type' => 'windows', 'scan_agent' => {'serial_number' => s_no, 'version' => '5.0.0'}}

          response.should be_successful
          JSON.parse(response.body).should be_nil
        end

      end
    end

    describe '#add_device' do

      it 'S3 API should be called when new asset is added' do
        @request.headers['AccessKey'] = @scan_agent.access_key
        allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
        expect(CloudAdapter::Storage).to receive(:store).once
        post :add_device, params: discovery_device_data
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @scan_agent.id)
        expect(trend.version).to be_eql @scan_agent.version
        expect(JSON.parse(response.body)['success']).to be_truthy
      end

      it 'should respond with false if error occurs' do
        @request.headers['AccessKey'] = @scan_agent.access_key
        allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError)
        post :add_device, params: discovery_device_data
        expect(JSON.parse(response.body)['success']).to be_falsey
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @scan_agent.id)
        error_msg = { action: :add_device, errors: 'StandardError' }
        expect(trend.last_error).to be_eql(error_msg.inspect)
      end

      it 'should add device information' do
        @scan_agent = create_scan_agent
        @request.headers['AccessKey'] = @scan_agent.access_key
        size_before_adding = Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count
        post :add_device, params: discovery_device_data
        expect(Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count).to eql(size_before_adding + 1)
        expect(response).to be_successful
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @scan_agent.id)
        expect(trend.version).to be_eql(@scan_agent.version)
        response.body.should =~ /Data has been enqueued successfully/
      end

      context 'model identification for mac using discovery dictionary itam_mac_model_identifier feature enabled' do

        before(:each) do
          @account.reload
          @account.features.reload.itam_mac_model_identifier.create
        end

        it 'should add device with model from discovery_dictionary table' do
          @scan_agent = create_scan_agent('mac', nil, true)
          @request.headers['AccessKey'] = @scan_agent.access_key
          Cmdb::Discovery::Configuration.create(key: 'MacBookPro16,4', value: 'Apple MacBook Pro (16-inch, 2019)', entry_type: 1)
          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_device_data({ type: 'Laptop', name: 'Test model identifier from table', manufacturer: 'Apple Inc.', model_identifier: 'MacBookPro16,4' })
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('Apple MacBook Pro (16-inch, 2019)')
        end

        it 'should add device with model from payload when discovery_dictionary table doesnot have entry' do
          @scan_agent = create_scan_agent('mac', nil, true)
          @request.headers['AccessKey'] = @scan_agent.access_key
          expect(Cmdb::Discovery::Configuration).to receive(:find_by).once
          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_device_data({ name: 'Test model identifier from table', manufacturer: 'Apple Inc.', model_identifier: 'MacBookPro16,4', model: 'Apple MacBook Pro (16-inch, 2019)' })
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('Apple MacBook Pro (16-inch, 2019)')
        end

        it 'should add device with model from model key when model_identifier is not present' do
          @scan_agent = create_scan_agent('mac', nil, true)
          @request.headers['AccessKey'] = @scan_agent.access_key
          expect(Cmdb::Discovery::Configuration).not_to receive(:find_by)
          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_device_data({ name: 'Test model identifier from table', manufacturer: 'Apple Inc.', model: 'Apple MacBook' })
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('Apple MacBook')
        end

        it 'should add device with model from payload for non-mac agents' do
          @scan_agent = create_scan_agent('windows', nil, true)
          @request.headers['AccessKey'] = @scan_agent.access_key
          expect(Cmdb::Discovery::Configuration).not_to receive(:find_by)
          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_device_data({ name: 'Test model name from payload', manufacturer: 'Dell', model: 'Surface Book'})
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model name from payload')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('Surface Book')
        end

        it 'should add device for windows agent' do
          @scan_agent = create_scan_agent('windows', nil, true)
          @request.headers['AccessKey'] = @scan_agent.access_key
          expect(Cmdb::Discovery::Configuration).not_to receive(:find_by)
          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_device_data({ name: 'Test model identifier from table', manufacturer: 'VCMware, Inc', model: 'VCMware Virtual Platform' })
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('VCMware Virtual Platform')
        end
      end

      context 'model identification for mac using discovery dictionary itam_mac_model_identifier feature disabled' do
        before(:each) do
          @account.reload
          @account.features.reload.itam_mac_model_identifier.destroy
        end

        it 'should not add device with model from discovery_dictionary table' do
          @scan_agent = create_scan_agent('mac', nil, true)
          @request.headers['AccessKey'] = @scan_agent.access_key
          Cmdb::Discovery::Configuration.create(key: 'MacBookPro16,4', value: 'Apple MacBook Pro (16-inch, 2019)', entry_type: 1)
          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_device_data({ type: 'Laptop', name: 'Test model identifier from table', manufacturer: 'Apple', model_identifier: 'MacBookPro16,4', model: 'MacBook' })
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('MacBook')
        end

      it 'should add device with model from payload when discovery_dictionary table doesnot have entry' do
          @scan_agent = create_scan_agent('mac', nil, true)
          @request.headers['AccessKey'] = @scan_agent.access_key
          expect(Cmdb::Discovery::Configuration).not_to receive(:find_by)
          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_device_data({ name: 'Test model identifier from table', manufacturer: 'Apple', model_identifier: 'MacBookPro16,4', model: 'Apple MacBook Pro' })
          end
          expect(response).to be_successful
          ci = Cmdb::ConfigItem.find_by(name: 'Test model identifier from table')
          expect(ci).not_to be_nil
          expect(ci.product_name).to be_eql('Apple MacBook Pro')
        end
      end

      context 'advanced itam' do
        before(:each) do
          @account.reload
          @account.enable_itam_advanced!
          sc_agent = create_scan_agent('windows', nil, true)
          @request.headers['AccessKey'] = sc_agent.access_key
        end

        after(:each) do
          @account.clear_itam_advanced!
        end

        it 'should not add device information on advanced itam' do
          size_before_adding = Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count
          post :add_device, params: discovery_device_data
          expect(Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count).to eql(size_before_adding)
          expect(response).to be_successful
          response_body = JSON.parse(response.body)
          expect(response_body).not_to be_nil
          expect(response_body['success']).to be_eql false
          expect(response_body['message']).to be_eql 'ITAM basic features are not accessible when ITAM advanced mode is enabled'
          expect(response_body['uninstall']).to be_eql true
        end
      end

      it 'should match assets with empty serial number by display name and asset type' do
        sc_agent = create_scan_agent('windows', nil, true)
        dup_sc_agent1 = create_scan_agent('windows', nil, true)
        dup_sc_agent2 = create_scan_agent('windows', nil, true)
        data_json = { 'items' => [{ 'Device':{ 'uuid': '1C724D56-3557-072B-7C74-89338C8AA72F', 'serial_number': 'VCMware-56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f', 'model': 'VCMware Virtual Platform', 'manufacturer': 'VCMware, Inc.', 'type': 'Computer', 'name': 'DESKTOP-HG92BSH-updated'}, 'ComputerInfo': { 'bios': 'INTEL  - 6040000', 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'netbiosDomain': 'FSCHILDDOMAIN0', 'total_virtual_memory': '9.24956130981445', 'total_physical_memory': '7.99956130981445'}, 'OperatingSystem': { 'os_version': '10.0.19042', 'os': 'Microsoft Windows 10 Enterprise', 'os_service_pack': '0.0'}, 'user': { 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'netbiosDomain': 'FSCHILDDOMAIN0', 'sAMAccountName': 'Administrator' }, 'Components': { 'logical_drive': [{ 'drive_name': 'C', 'file_type': 'NTFS', 'capacity': '79', 'drive_type': 'Local', 'free_space': '5' }], 'processor': [{ 'model': 'Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz', 'manufacturer': 'GenuineIntel', 'no_of_cores': '1', 'cpu_speed': '2.397' }], 'network_adapter': [{ 'nic': ' Intel(R) 82574L Gigabit Network Connection', 'mac_address': '00:0C:29:8A:A7:2F', 'ip_addr': '192.168.5.22', 'dhcp_enabled': 'True' }] }, 'Softwares': { 'applications': [{ 'softwareLocation': 'C:', 'softwarePublisher': 'Microsoft Corporation', 'softwareName': 'Microsoft Windows 10 Enterprise', 'softwareInstallDate': '20210505', 'softwareVersion': '10.0.19042', 'operatingSystem': 'true' }, { 'softwareLocation': '', 'softwarePublisher': 'Nmap Project', 'softwareName': 'Npcap 0.996', 'softwareInstallDate': '2021/09/23', 'softwareVersion': '0.996', 'operatingSystem': 'false' }] }, 'AuditInfo': { 'last_scan_time': '1635757020806', 'last_scan_status': '0', 'last_successful_audit_time': '1635757020806' }, 'CloudInfo': { 'instance_id': '', 'provider': '' } }], 'scan_agent' => {} }
        ci_to_match = create_config_item({ ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:computer]].id, name: data_json['items'][0][:Device][:name], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": '' } })
        dup_ci = create_config_item({ ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:other_devices]], name: data_json['items'][0][:Device][:name], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": '' } })
        dup_sc_agent1.update(config_item_id: ci_to_match.id)
        dup_sc_agent2.update(config_item_id: dup_ci.id)
        @request.headers['AccessKey'] = sc_agent.access_key
        Sidekiq::Testing.inline! do
          post :add_device, params: data_json
        end
        expect(response).to be_successful
        expect(ci_to_match.reload.last_updated_source_id).to be_eql sc_agent.id
        ci_to_match.destroy
        dup_ci.destroy
      end

      it 'should not update device information if discovery is disabled' do
        sc_agent = create_scan_agent('windows', nil, true)
        @request.headers['AccessKey'] = sc_agent.access_key
        data_json = { 'items' => [{ 'Device':{ 'uuid': '1C724D56-3557-072B-7C74-89338C8AA72F', 'serial_number': 'VCMware-56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f', 'model': 'VCMware Virtual Platform', 'manufacturer': 'VCMware, Inc.', 'type': 'Computer', 'name': 'DESKTOP-HG92BSH-updated'}, 'ComputerInfo': { 'bios': 'INTEL  - 6040000', 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'netbiosDomain': 'FSCHILDDOMAIN0', 'total_virtual_memory': '9.24956130981445', 'total_physical_memory': '7.99956130981445'}, 'OperatingSystem': { 'os_version': '10.0.19042', 'os': 'Microsoft Windows 10 Enterprise', 'os_service_pack': '0.0'}, 'user': { 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'netbiosDomain': 'FSCHILDDOMAIN0', 'sAMAccountName': 'Administrator' }, 'Components': { 'logical_drive': [{ 'drive_name': 'C', 'file_type': 'NTFS', 'capacity': '79', 'drive_type': 'Local', 'free_space': '5' }], 'processor': [{ 'model': 'Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz', 'manufacturer': 'GenuineIntel', 'no_of_cores': '1', 'cpu_speed': '2.397' }], 'network_adapter': [{ 'nic': ' Intel(R) 82574L Gigabit Network Connection', 'mac_address': '00:0C:29:8A:A7:2F', 'ip_addr': '192.168.5.22', 'dhcp_enabled': 'True' }] }, 'Softwares': { 'applications': [{ 'softwareLocation': 'C:', 'softwarePublisher': 'Microsoft Corporation', 'softwareName': 'Microsoft Windows 10 Enterprise', 'softwareInstallDate': '20210505', 'softwareVersion': '10.0.19042', 'operatingSystem': 'true' }, { 'softwareLocation': '', 'softwarePublisher': 'Nmap Project', 'softwareName': 'Npcap 0.996', 'softwareInstallDate': '2021/09/23', 'softwareVersion': '0.996', 'operatingSystem': 'false' }] }, 'AuditInfo': { 'last_scan_time': '1635757020806', 'last_scan_status': '0', 'last_successful_audit_time': '1635757020806' }, 'CloudInfo': { 'instance_id': '', 'provider': '' } }], 'scan_agent' => {} }
        ci = create_config_item({ author_type: 'Itil::ScanAgent', is_discovery_enabled: false, ci_type_id: @account.ci_types.laptop, name: data_json['items'][0][:Device][:name], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": data_json['items'][0][:Device][:serial_number] } })
        sc_agent.update(config_item_id: ci.id)
        data_json['items'][0][:Device][:name] = 'Changed-DESKTOP-HG92BSH-updated'
        size_before_adding = Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count
        post :add_device, params: data_json
        expect(Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count).to eql(size_before_adding)
        expect(response).to be_successful
        response.body.should =~ /Discovery is disabled for the asset/
        ci.destroy
      end

      it 'should update device information and create source mapping for update on existing asset' do
        sc_agent = create_scan_agent('windows', nil, true)
        @request.headers['AccessKey'] = sc_agent.access_key
        data_json = { 'items' => [{ 'Device':{ 'uuid': '1C724D56-3557-072B-7C74-89338C8AA72F', 'serial_number': 'VCMware-56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f', 'model': 'VCMware Virtual Platform', 'manufacturer': 'VCMware, Inc.', 'type': 'Computer', 'name': 'DESKTOP-HG92BSH-updated'}, 'ComputerInfo': { 'bios': 'INTEL  - 6040000', 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'netbiosDomain': 'FSCHILDDOMAIN0', 'total_virtual_memory': '9.24956130981445', 'total_physical_memory': '7.99956130981445'}, 'OperatingSystem': { 'os_version': '10.0.19042', 'os': 'Microsoft Windows 10 Enterprise', 'os_service_pack': '0.0'}, 'user': { 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'netbiosDomain': 'FSCHILDDOMAIN0', 'sAMAccountName': 'Administrator' }, 'Components': { 'logical_drive': [{ 'drive_name': 'C', 'file_type': 'NTFS', 'capacity': '79', 'drive_type': 'Local', 'free_space': '5' }], 'processor': [{ 'model': 'Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz', 'manufacturer': 'GenuineIntel', 'no_of_cores': '1', 'cpu_speed': '2.397' }], 'network_adapter': [{ 'nic': ' Intel(R) 82574L Gigabit Network Connection', 'mac_address': '00:0C:29:8A:A7:2F', 'ip_addr': '192.168.5.22', 'dhcp_enabled': 'True' }] }, 'Softwares': { 'applications': [{ 'softwareLocation': 'C:', 'softwarePublisher': 'Microsoft Corporation', 'softwareName': 'Microsoft Windows 10 Enterprise', 'softwareInstallDate': '20210505', 'softwareVersion': '10.0.19042', 'operatingSystem': 'true' }, { 'softwareLocation': '', 'softwarePublisher': 'Nmap Project', 'softwareName': 'Npcap 0.996', 'softwareInstallDate': '2021/09/23', 'softwareVersion': '0.996', 'operatingSystem': 'false' }] }, 'AuditInfo': { 'last_scan_time': '1635757020806', 'last_scan_status': '0', 'last_successful_audit_time': '1635757020806' }, 'CloudInfo': { 'instance_id': '', 'provider': '' } }], 'scan_agent' => {} }
        ci = create_config_item({ author_type: 'User', is_discovery_enabled: true, ci_type_id: @account.ci_types.laptop, name: data_json['items'][0][:Device][:name], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": data_json['items'][0][:Device][:serial_number] } })
        sc_agent.update(config_item_id: ci.id)
        data_json['items'][0][:Device][:name] = 'Changed-DESKTOP-HG92BSH-updated'
        Sidekiq::Testing.inline! do
          post :add_device, params: data_json
        end
        expect(response).to be_successful
        expect(ci.source_mappings.reload.blank?).to eq(false)
        expect(ci.source_mappings.count).to eq(2)
        expect(ci.sources.pluck(:name)).to include('Discovery Agent')
      end

      it 'should update device information and update source mapping for update on existing asset' do
        sc_agent = create_scan_agent('windows', nil, true)
        @request.headers['AccessKey'] = sc_agent.access_key
        data_json = { 'items' => [{ 'Device':{ 'uuid': '1C724D56-3557-072B-7C74-89338C8AA72F', 'serial_number': 'VCMware-56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f', 'model': 'VCMware Virtual Platform', 'manufacturer': 'VCMware, Inc.', 'type': 'Computer', 'name': 'DESKTOP-HG92BSH-updated'}, 'ComputerInfo': { 'bios': 'INTEL  - 6040000', 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'netbiosDomain': 'FSCHILDDOMAIN0', 'total_virtual_memory': '9.24956130981445', 'total_physical_memory': '7.99956130981445'}, 'OperatingSystem': { 'os_version': '10.0.19042', 'os': 'Microsoft Windows 10 Enterprise', 'os_service_pack': '0.0'}, 'user': { 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'netbiosDomain': 'FSCHILDDOMAIN0', 'sAMAccountName': 'Administrator' }, 'Components': { 'logical_drive': [{ 'drive_name': 'C', 'file_type': 'NTFS', 'capacity': '79', 'drive_type': 'Local', 'free_space': '5' }], 'processor': [{ 'model': 'Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz', 'manufacturer': 'GenuineIntel', 'no_of_cores': '1', 'cpu_speed': '2.397' }], 'network_adapter': [{ 'nic': ' Intel(R) 82574L Gigabit Network Connection', 'mac_address': '00:0C:29:8A:A7:2F', 'ip_addr': '192.168.5.22', 'dhcp_enabled': 'True' }] }, 'Softwares': { 'applications': [{ 'softwareLocation': 'C:', 'softwarePublisher': 'Microsoft Corporation', 'softwareName': 'Microsoft Windows 10 Enterprise', 'softwareInstallDate': '20210505', 'softwareVersion': '10.0.19042', 'operatingSystem': 'true' }, { 'softwareLocation': '', 'softwarePublisher': 'Nmap Project', 'softwareName': 'Npcap 0.996', 'softwareInstallDate': '2021/09/23', 'softwareVersion': '0.996', 'operatingSystem': 'false' }] }, 'AuditInfo': { 'last_scan_time': '1635757020806', 'last_scan_status': '0', 'last_successful_audit_time': '1635757020806' }, 'CloudInfo': { 'instance_id': '', 'provider': '' } }], 'scan_agent' => {} }
        RequestStore.store[:discovery_author] = 'Discovery Agent'
        ci = create_config_item({ author_type: 'Itil::ScanAgent', is_discovery_enabled: true, ci_type_id: @account.ci_types.laptop, name: data_json['items'][0][:Device][:name], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": data_json['items'][0][:Device][:serial_number] } })
        sc_agent.update(config_item_id: ci.id)
        expect(ci.source_mappings.blank?).to eq(false)
        old_updated_at = ci.source_mappings.first.updated_at
        data_json['items'][0][:Device][:name] = 'Changed-DESKTOP-HG92BSH-updated'
        # Advance time so source_mapping's updated_at is written in a new second (avoids flakiness when DB has second precision)
        travel_to(old_updated_at + 1.second) do
          Sidekiq::Testing.inline! do
            post :add_device, params: data_json
          end
        end
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: sc_agent.id)
        expect(trend.version).to be_eql(sc_agent.version)
        expect(response).to be_successful
        expect(ci.source_mappings.reload.blank?).to eq(false)
        expect(ci.sources.pluck(:name)).to eql(['Discovery Agent'])
        expect(ci.source_mappings.reload.first.updated_at).not_to eq(old_updated_at)
      end

      context 'managed asset redis key changes' do
        before :each do
          @sc_agent = create_scan_agent('windows', nil, true)
          @request.headers['AccessKey'] = @sc_agent.access_key
          @redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
          remove_others_redis_key(@redis_key)
        end

        after :each do
          @sc_agent.destroy
          remove_others_redis_key(@redis_key)
        end

        it 'should increment redis key when agent adds new asset' do
          discovery_info = discovery_device_data(name: Faker::Name.name)
          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_info
          end
          asset = @account.config_items.find_by(name: discovery_info['items'][0][:Device][:name])
          expect(asset).not_to be_nil
          expect(get_others_redis_key(@redis_key).to_i).to be_eql(1)
        end

        it 'should decrement redis key when agent added asset is destroyed' do
          discovery_info = discovery_device_data(name: Faker::Name.name)
          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_info
          end
          asset = @account.config_items.find_by(name: discovery_info['items'][0][:Device][:name])
          expect(asset).not_to be_nil
          expect(get_others_redis_key(@redis_key).to_i).to be_eql(1)
          asset.destroy
          expect(get_others_redis_key(@redis_key).to_i).to be_eql(0)
        end

        it 'should not update author type of user created asset and increment redis key' do
          data_json = { 'items' => [{ 'Device':{ 'uuid': '1C724D56-3557-072B-7C74-89338C8AA72F', 'serial_number': 'VCMware-56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f', 'model': 'VCMware Virtual Platform', 'manufacturer': 'VCMware, Inc.', 'type': 'Computer', 'name': 'DESKTOP-HG92BSH-updated'}, 'ComputerInfo': { 'bios': 'INTEL  - 6040000', 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'netbiosDomain': 'FSCHILDDOMAIN0', 'total_virtual_memory': '9.24956130981445', 'total_physical_memory': '7.99956130981445'}, 'OperatingSystem': { 'os_version': '10.0.19042', 'os': 'Microsoft Windows 10 Enterprise', 'os_service_pack': '0.0'}, 'user': { 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'netbiosDomain': 'FSCHILDDOMAIN0', 'sAMAccountName': 'Administrator' }, 'Components': { 'logical_drive': [{ 'drive_name': 'C', 'file_type': 'NTFS', 'capacity': '79', 'drive_type': 'Local', 'free_space': '5' }], 'processor': [{ 'model': 'Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz', 'manufacturer': 'GenuineIntel', 'no_of_cores': '1', 'cpu_speed': '2.397' }], 'network_adapter': [{ 'nic': ' Intel(R) 82574L Gigabit Network Connection', 'mac_address': '00:0C:29:8A:A7:2F', 'ip_addr': '192.168.5.22', 'dhcp_enabled': 'True' }] }, 'Softwares': { 'applications': [{ 'softwareLocation': 'C:', 'softwarePublisher': 'Microsoft Corporation', 'softwareName': 'Microsoft Windows 10 Enterprise', 'softwareInstallDate': '20210505', 'softwareVersion': '10.0.19042', 'operatingSystem': 'true' }, { 'softwareLocation': '', 'softwarePublisher': 'Nmap Project', 'softwareName': 'Npcap 0.996', 'softwareInstallDate': '2021/09/23', 'softwareVersion': '0.996', 'operatingSystem': 'false' }] }, 'AuditInfo': { 'last_scan_time': '1635757020806', 'last_scan_status': '0', 'last_successful_audit_time': '1635757020806' }, 'CloudInfo': { 'instance_id': '', 'provider': '' } }], 'scan_agent' => {} }
          ci = create_config_item({ author_type: 'User', is_discovery_enabled: true, ci_type_id: @account.ci_types.laptop, name: data_json['items'][0][:Device][:name], level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": data_json['items'][0][:Device][:serial_number] } })
          expect(get_others_redis_key(@redis_key).to_i).to be_eql(0)
          @sc_agent.update(config_item_id: ci.id)
          data_json['items'][0][:Device][:name] = 'Changed-DESKTOP-HG92BSH-updated'
          Sidekiq::Testing.inline! do
            post :add_device, params: data_json
          end
          expect(ci.reload.name).to eq('Changed-DESKTOP-HG92BSH-updated')
          expect(ci.reload.author_type).to eq('User')
          expect(get_others_redis_key(@redis_key).to_i).to be_eql(1)
        end
      end

      it 'should fail due to invalid access_key' do
        @request.headers['AccessKey'] = @scan_agent.access_key + 'test'
        post :add_device, params: discovery_device_data
        expect(response).to be_successful
        response.body.should be_blank
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @scan_agent.id)
        error_msg = { action: :add_device, errors: 'Signature verification raised' }
        expect(trend.last_error).to be_eql(error_msg.inspect)
      end

      it 'should throw feature missing response when cmdb feature is not present' do
        @account.features.cmdb.destroy
        sc_agent = create_scan_agent('windows', nil, true)
        @request.headers['AccessKey'] = sc_agent.access_key
        post :add_device, params: discovery_device_data
        expect(response).to be_successful
        expect(JSON.parse(response.body)['requires_feature']).to be_eql false
      ensure
        @account.features.cmdb.create
        sc_agent.destroy
      end

      it 'should add the device in primary workspace for discovered assets and add corresponding source mapping entry' do
        begin
          sc_agent = create_scan_agent('windows', nil, true)
          @request.headers['AccessKey'] = sc_agent.access_key
          discovery_info = discovery_device_data(name: Faker::Name.name)
          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_info
          end
          ci = @account.config_items.find_by(name: discovery_info['items'][0][:Device][:name])
          expect(ci.workspace_id).to eql(Workspace.primary_workspace.display_id)
          expect(ci.sources.pluck(:name)).to eql(['Discovery Agent'])
        end
      end

      context '#add_device for serial number validation', :sidekiq_testing_inline do

        before(:each) do
          @existing_asset_one = create_config_item({ name: 'Test Asset Name', ci_type_id: @account.ci_types.computer.id, level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": 'TESTSERIAL1' }})
          @existing_asset_two = create_config_item({ name: 'Test Asset Name', ci_type_id: @account.ci_types.computer.id, level_field_attributes: { "serial_number_#{@account.ci_types.hardware.id}": 'TESTSERIAL2' }})
          @existing_sc_agent_one = create_scan_agent('windows', nil, true)
          @existing_sc_agent_two = create_scan_agent('windows', nil, true)
          @existing_sc_agent_one.update(config_item_id: @existing_asset_one.id)
          @existing_sc_agent_two.update(config_item_id: @existing_asset_two.id)
          @sc_agent = create_scan_agent('windows', nil, true)
          @request.headers['AccessKey'] = @sc_agent.access_key
        end

        it 'should create a new asset if asset name is same but serial number is different for existing assets' do
          new_asset_serial_number = 'TESTSERIAL3'
          discovery_device_data_params = discovery_device_data({ serial_number: new_asset_serial_number, name: @existing_asset_one.name })
          post :add_device, params: discovery_device_data_params
          new_asset = Cmdb::CiLevel_0Field.find_by(account_id: @account.id, string_ci_02: new_asset_serial_number)
          expect(new_asset).not_to be_nil
          expect(new_asset.config_item_id).not_to eq(@existing_asset_one.id)
          expect(new_asset.config_item_id).not_to eq(@existing_asset_two.id)
          new_asset.destroy
        end

        it 'should not create a new asset if serial number is empty' do
          discovery_device_data_params = discovery_device_data({ serial_number: '', name: @existing_asset_one.name })
          post :add_device, params: discovery_device_data_params
          expect(@account.config_items.where(name: 'Test Asset Name').count).to eq(2)
        end

        it 'should not create a new asset if serial number is invalid' do
          new_asset_serial_number = 'SERIAL#'
          discovery_device_data_params = discovery_device_data({ serial_number: new_asset_serial_number, name: @existing_asset_one.name })
          post :add_device, params: discovery_device_data_params
          new_asset = Cmdb::CiLevel_0Field.find_by(account_id: @account.id, string_ci_02: new_asset_serial_number)
          expect(new_asset).to be_nil
          expect(@account.config_items.where(name: 'Test Asset Name').count).to eq(2)
        end
      end

      describe '#' do
        before_all do
          RequestStore.clear!
        end
        before do
          @account.reload
          key = Redis::RedisKeys::SEARCH_KEY % { account_id: @account.id, klass_name: Itil::ScanAgent, id: @scan_agent.id }
          (remove_others_redis_key key) if get_others_redis_key(key)  # removing redis key, to make sure scan_agent queue is enqueued again
        end

        it 'should add device even though the timezone (access_key_secret_tmp) is changed.' do
          @scan_agent = create_scan_agent
          ak_secret = "#{@scan_agent.created_at.to_fs(:db)}_#{@scan_agent.account_id}"
          ak = JWT.encode({'id' => @scan_agent.id}, ak_secret)
          @request.headers['AccessKey'] = ak
          size_before_adding = Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count
          post :add_device, params: discovery_device_data
          expect(Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count).to eql(size_before_adding + 1)
          expect(response).to be_successful
          response.body.should =~ /Data has been enqueued successfully/
        end

        it "should add device even if the account's time zone is changed after issuing the access_key" do
          @scan_agent = create_scan_agent
          ak_secret = "#{@scan_agent.created_at.in_time_zone('US/Eastern').to_fs(:db)}_#{@scan_agent.account_id}"
          ak = JWT.encode({'id' => @scan_agent.id}, ak_secret)
          @request.headers['AccessKey'] = ak
          size_before_adding = Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count
          post :add_device, params: discovery_device_data
          expect(Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count).to eql(size_before_adding + 1)
          expect(response).to be_successful
          response.body.should =~ /Data has been enqueued successfully/
        end

        it 'should fetch the new access_key in response header if the same is changed in server side' do
          @scan_agent = create_scan_agent
          ak_secret = "#{@scan_agent.created_at.in_time_zone('US/Eastern').to_fs(:db)}_#{@scan_agent.account_id}"
          ak = JWT.encode({'id' => @scan_agent.id}, ak_secret)
          @request.headers['AccessKey'] = ak
          @request.headers['AgentVersion'] = '2.0.0'
          size_before_adding = Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count
          post :add_device, params: discovery_device_data
          expect(Sidekiq::Queues.jobs_by_queue['heavyjob_agent'].count).to eql(size_before_adding + 1)
          expect(response).to be_successful
          response.body.should =~ /Data has been enqueued successfully/
        end

        it 'should set empty software version if sanitized version is greater than max limit' do
          ci = create_config_item({ name: 'test data', ci_type_id: @account.ci_types.computer.id })
          scan_agent = create_scan_agent('windows', ci)
          ak_secret = "#{scan_agent.created_at.in_time_zone('US/Eastern').to_fs(:db)}_#{scan_agent.account_id}"
          ak = JWT.encode({'id' => scan_agent.id}, ak_secret)
          @request.headers['AccessKey'] = ak
          app_version = 'j' * (Cmdb::Discovery::Constants::TEXT_FIELD_MAX_LENGTH + 1) # greater than 255 chars
          sw_name = "uTorrent_#{Time.zone.now.to_i}"
          discovery_device_data_params = discovery_device_data({Softwares: {applications: [{ 'softwareLocation': '', 'softwarePublisher': '', 'softwareName': sw_name, 'softwareInstallDate': '', 'softwareVersion': app_version, 'operatingSystem': 'false' }]}})

          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_device_data_params
          end

          app = @account.cmdb_applications.find_by(name: sw_name)
          app_inst = app.application_installations.first
          expect(app_inst.application_version).to be_nil
        end

        it 'should set software version if sanitized version is less than max limit' do
          ci = create_config_item({ name: 'test data', ci_type_id: @account.ci_types.computer.id })
          scan_agent = create_scan_agent('windows', ci)
          ak_secret = "#{scan_agent.created_at.in_time_zone('US/Eastern').to_fs(:db)}_#{scan_agent.account_id}"
          ak = JWT.encode({'id' => scan_agent.id}, ak_secret)
          @request.headers['AccessKey'] = ak
          app_version = "19.4.2<html>\u0000\u0000\u0001"
          sw_name = "uTorrent_#{Time.zone.now.to_i}"
          discovery_device_data_params = discovery_device_data({Softwares: {applications: [{ 'softwareLocation': '', 'softwarePublisher': '', 'softwareName': sw_name, 'softwareInstallDate': '', 'softwareVersion': app_version, 'operatingSystem': 'false' }]}})

          Sidekiq::Testing.inline! do
            post :add_device, params: discovery_device_data_params
          end

          app = @account.cmdb_applications.find_by(name: sw_name)
          app_inst = app.application_installations.first
          expected_app_version = RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(app_version.dup).try(:gsub, '&amp;', '&'))
          expect(app_inst.application_version).to be_eql(expected_app_version)
        end

      end

      it 'should return blank response if the agent status is uninstalled' do
        temp_agent = create_scan_agent
        @request.headers['AccessKey'] = temp_agent.access_key
        temp_agent.status = 1
        temp_agent.save!

        post :add_device, params: discovery_device_data
        expect(response).to be_successful
        response.body.should be_blank
        temp_agent.config_item.destroy
        temp_agent.destroy
      end

      it 'should return blank response if the agent is uninstalled from server side' do
        temp_agent = create_scan_agent
        @request.headers['AccessKey'] = temp_agent.access_key
        temp_agent.uninstalled = true
        temp_agent.save!

        post :add_device, params: discovery_device_data
        expect(response).to be_successful
        resp_json = JSON.parse(response.body)
        resp_json['success'].should be_eql false
        resp_json['uninstall'].should be_eql true
        temp_agent.config_item.destroy
        temp_agent.destroy
      end

      describe '#add_device for cloud asset discovery', :sidekiq_testing_inline do
        context 'D42 phase one flow' do # Flow after D42 phase1
          before_all do
            Account.current.enable_advanced_cloud_hierarchy_migration!
            SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, new_cloud_hierarchy_fixtures)
            @computer = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:computer])
            @compute_aws_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_aws_vm])
            @compute_azure_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_azure_vm])
            @compute_vmware_vcenter_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_vmware_vcenter_vm])
          end

          after(:all) do
            Account.current.clear_advanced_cloud_hierarchy_migration!
          end

          context "new sign ups" do
            before_all do
              Account.current.clear_itam_cloud_compute_old!
            end

            it 'should create asset under hardware if instance id is present and asset is not found' do
              scan_agent_payload = { "items" => [{   "Device" => {"name" => "Test_Cloud_asset_#{Time.now.to_i}", "serial_number" => "TESTVM123", "model" => "PowerEdge R530", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4"},
                                                     "ComputerInfo" => {"total_physical_memory" => "127.91 GB"},
                                                     "OperatingSystem" => {"os" => "VMware ESXi", "os_version" => "6.5.0"},
                                                     "Components" => {"processor" => [{"model" => "Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz", "manufacturer" => "Dell Inc.", "cpu_speed" => "2.34 GHz", "no_of_cores" => "12", "socket" => "2", "cores_per_socket" => "6", "logical_processor" => "24", "hyperthread" => "Active"}], "datastore" => [{"name" => "FS-DC-DTS-102", "type" => "VMFS", "capacity" => "3901 GB", "freespace" => "156.43 GB", "location" => "/vmfs/volumes/55535534-f978eed5-c88e-44a84223fb5d"}]},
                                                     "CloudInfo" => {"instance_id" => "i-#{Time.now.to_i}", "provider" => "AWS"}
                                                 }], "scan_agent" => {} }
              sc_agent = create_scan_agent('windows', nil, true)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              cloud_ci = @account.config_items.find_by(name: scan_agent_payload['items'][0]['Device']['name'])
              expect(cloud_ci.ci_type_id).to be_eql(@compute_aws_vm_type.id)
              expect(sc_agent.reload.config_item_id).to be_eql cloud_ci.id
              cloud_ci.destroy
            end

            it "should update both level fields and software installation if asset if found" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' } })  # os field of cloud asset should be updated by probe
              aws_asset = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', aws_asset)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              expect(aws_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
              expect(aws_asset.application_installations.count).to be > 0
              aws_asset.destroy
            end

            it "should follow hardware discovery if cloud info is not present and cloud asset is not linked with scan agent" do
              sc_agent = create_scan_agent('windows', nil, true)
              @request.headers['AccessKey'] = sc_agent.access_key
              scan_agent_payload = discovery_device_data({ name: "hardware_test_asset_#{Time.now.to_i}", serial_number: 'test-sno', model: 'Win10', manufacturer: 'Microsoft', CloudInfo: { instance_id: '', provider: '' }})
              post :add_device, params: scan_agent_payload
              ci = @account.config_items.find_by(name: scan_agent_payload['items'][0][:Device][:name])
              expect(ci.ci_type.id).to be_eql @computer.id
              ci.destroy
            end
          end

          context "Both hierarchy present" do
            before_all do
              Account.current.enable_itam_cloud_compute_old!
              @cloud_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:cloud]]
              @aws_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_vm])
              @vmware_vcenter_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:vmware_vcenter_vm])
              @cloud_add_device_data = discovery_device_data({ model: 'VMware Virtual Platform', manufacturer: 'VMware, Inc.', CloudInfo: { instance_id: 'INS1234TANCE', provider: 'AWS' } })
              @cloud_ci_data = { 'name': 'DESKTOP-HG92BSH', 'ci_type_id': @aws_vm_type.id, 'author_type': 'Cmdb::AwsDiscovery', 'level_field_attributes': { "item_id_#{@aws_vm_type.parent_ci_type}": 'INS1234TANCE' } }
            end
            after(:all) do
              Account.current.clear_itam_cloud_compute_old!
            end

            it "should update both level fields and software installation if asset is found in new hierarchy" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' } })  # os field of cloud asset should be updated by probe
              aws_asset = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', aws_asset)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              expect(aws_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
              expect(aws_asset.application_installations.count).to be > 0
              aws_asset.destroy
            end

            it "should update both level fields and software installation if compute vmware vcenter asset is found in new hierarchy" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_vmware_vcenter_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'VMWARE_VCENTER' } })  # os field of cloud asset should be updated by probe
              aws_asset = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', aws_asset)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              expect(aws_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
              expect(aws_asset.application_installations.count).to be > 0
              aws_asset.destroy
            end

            it "should update software installation if cloud vmware vcenter asset is found in cloud hierarchy" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @vmware_vcenter_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'VMWARE_VCENTER' } })  # os field of cloud asset should be updated by probe
              aws_asset = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', aws_asset)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              expect(aws_asset.application_installations.count).to be > 0
              aws_asset.destroy
            end

            it "should update software installation alone and link cloud asset to scan agent if cloud asset is created by cloud discovery" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @aws_vm_type.id, 'author_type': 'Cmdb::AwsDiscovery', 'level_field_attributes': { "item_id_#{@aws_vm_type.parent_ci_type}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' }, 'Softwares' => {'applications' => [{'softwareLocation' => '/Users/user/Library/Printers/192.168.0.27.app', 'softwarePublisher' => '-', 'softwareName' => '192.168.0', 'softwareInstallDate' => '-', 'softwareVersion' => '12', 'operatingSystem' => 'false'}, {'softwareLocation' => '/Users/user/Desktop/mskarthick/Library/Application Support/Google/Chrome/Default/Web Applications/_crx_clgddkicplcbgjfobecebadodeggpghp/Default clgddkicplcbgjfobecebadodeggpghp.app', 'softwarePublisher' => '-', 'softwareName' => '2048', 'softwareInstallDate' => '-', 'softwareVersion' => '42.0.2311.135', 'operatingSystem' => 'false'}, {'softwareLocation' => '/System/Library/PrivateFrameworks/AOSKit.framework/Versions/A/Helpers/AOSHeartbeat.app', 'softwarePublisher' => '-', 'softwareName' => 'AOSHeartbeat', 'softwareInstallDate' => '-', 'softwareVersion' => '1.07', 'operatingSystem' => 'false'}]} })  # os field of cloud asset should not be updated by scan agent
              cloud_ci = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', nil, true)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              expect(cloud_ci.application_installations.count).to be > 0
              expect(cloud_ci.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_nil
              expect(sc_agent.reload.config_item_id).to be_eql cloud_ci.id
              cloud_ci.destroy
            end

            it 'should send every day response for cloud asset discovery if cloud asset is not found and mkp app installed' do
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'AWS Cloud Discovery'}}]})
              scan_agent_payload = discovery_device_data({ name: "Test_Cloud_asset_#{Time.now.to_i}", CloudInfo: { instance_id: "i-#{Time.now.to_i}", provider: 'AWS' } })
              sc_agent = create_scan_agent('windows', nil, true)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              cloud_ci = @account.config_items.find_by(name: scan_agent_payload['items'][0][:Device][:name])
              expect(cloud_ci).to be_nil
              expect(sc_agent.reload.config_item_id).to be_nil
              expect(response).to be_successful
              response_body = JSON.parse(response.body)
              expect(response_body['success']).to be_eql true
              expect(response_body['retry']).to be_eql 'every_day'
            end

            it 'should create asset under hardware if cloud asset is not found and mkp app is not installed' do
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: []})
              scan_agent_payload = discovery_device_data({ name: "Test_Cloud_asset_#{Time.now.to_i}", OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: "i-#{Time.now.to_i}", provider: 'AWS' } })
              sc_agent = create_scan_agent('windows', nil, true)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              cloud_ci = @account.config_items.find_by(name: scan_agent_payload['items'][0][:Device][:name])
              expect(cloud_ci.application_installations.count).to be > 0
              expect(cloud_ci.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
              expect(sc_agent.reload.config_item_id).to be_eql cloud_ci.id
              cloud_ci.destroy
            end

            it "should ignore the payload if more than one vmware vcenter asset is matched" do
              test_vm_bios_id = "Vmabcd"
              vcenter_assets = []
              2.times do |i|
                vcenter_asset_data = { 'name': "Test_vcenter_asset_#{i}_#{Time.now.to_i}", 'ci_type_id': @compute_vmware_vcenter_vm_type.id, 'author_type': 'Cmdb::VMwareVCenterDiscovery', 'level_field_attributes': { "bios_uuid_#{@compute_vmware_vcenter_vm_type.id}": test_vm_bios_id } }
                vcenter_assets << create_config_item(vcenter_asset_data)
              end
              sc_agent = create_scan_agent('windows', nil, true)
              scan_agent_payload = discovery_device_data({ name: "test vmware vcenter asset", OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_vm_bios_id, provider: 'VMWARE_VCENTER' } })
              @request.headers['AccessKey'] = sc_agent.access_key
              expect(SidekiqWorker).not_to receive(:enqueue).with(Cmdb::ScanAgentWorker, any_args)
              post :add_device, params: scan_agent_payload
              expect(sc_agent.reload.config_item_id).to be_nil
              vcenter_assets.each { |asset| asset.destroy }
            end

            it "should follow hardware discovery if cloud info is not present and cloud asset is not linked with scan agent" do
              sc_agent = create_scan_agent('windows', nil, true)
              @request.headers['AccessKey'] = sc_agent.access_key
              scan_agent_payload = discovery_device_data({ name: "hardware_test_asset_#{Time.now.to_i}", serial_number: 'test-sno', model: 'Win10', manufacturer: 'Microsoft', CloudInfo: { instance_id: '', provider: '' }})
              post :add_device, params: scan_agent_payload
              ci = @account.config_items.find_by(name: scan_agent_payload['items'][0][:Device][:name])
              expect(ci.ci_type_id).to be_eql @computer.id
              ci.destroy
            end

            it "should update asset if cloud info is not present but asset is linked with scan agent" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@computer.id}}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, serial_number: "sno1a2b3c", model: 'Amazon aws', manufacturer: 'Amazon', OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' } })
              cloud_ci = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', cloud_ci)
              @request.headers['AccessKey'] = sc_agent.access_key
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'dummy app'}}]})
              post :add_device, params: scan_agent_payload
              expect(cloud_ci.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
              expect(cloud_ci.application_installations.count).to be > 0
              cloud_ci.destroy
            end

            it "should update azure asset if cloud info is not present but asset is linked with scan agent" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_azure_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, serial_number: "sno1a2b3c-azure", model: 'MS 2019', manufacturer: 'Microsoft', OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' } })
              cloud_ci = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', cloud_ci)
              @request.headers['AccessKey'] = sc_agent.access_key
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'dummy app'}}]})
              post :add_device, params: scan_agent_payload
              expect(cloud_ci.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
              expect(cloud_ci.application_installations.count).to be > 0
              cloud_ci.destroy
            end

            it "should update vmware vcenter asset if cloud info is not present but asset is linked with scan agent" do
              test_asset_name, test_asset_item_id, test_bios_uuid = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}", "bios_uuid_#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_vmware_vcenter_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id, "bios_uuid_#{@compute_vmware_vcenter_vm_type.id}" => test_bios_uuid } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, serial_number: "sno1a2b3c-azure", model: 'MS 2019', manufacturer: 'Vmware', OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' } })
              cloud_ci = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', cloud_ci)
              @request.headers['AccessKey'] = sc_agent.access_key
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'dummy app'}}]})
              post :add_device, params: scan_agent_payload
              expect(cloud_ci.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
              expect(cloud_ci.application_installations.count).to be > 0
              cloud_ci.destroy
            end

            it "should update azure vm asset if cloud info is not present but cloud vm is identified by uuid" do
              uuid = "abc123"
              test_asset_name = "test_azure_asset_#{Time.now.to_i}"
              azure_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_azure_vm_type.id, 'author_type': 'Cmdb::AzureDiscovery', 'level_field_attributes': { "item_id_#{@computer.id}": uuid } }
              azure_asset = create_config_item(azure_asset_data)
              sc_agent = create_scan_agent('windows', nil, true)
              @request.headers['AccessKey'] = sc_agent.access_key
              scan_agent_payload = discovery_device_data({ name: test_asset_name, uuid: uuid, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' } })
              post :add_device, params: scan_agent_payload
              expect(azure_asset.application_installations.count).to be > 0
              expect(sc_agent.reload.config_item_id).to be_eql azure_asset.id
              azure_asset.destroy
            end

            it 'should set provider value as VMWARE VCENTER when vmware vcenter vm is created' do
              test_asset_name, test_vm_bios_id = "Vmware-asset-#{Time.now.to_i}", "Vmabcd-#{Time.now.to_i}"
              scan_agent_payload = discovery_device_data({ name: test_asset_name, serial_number: 'sno1a2b3c-vmwarevcenter', model: 'VMware Virtual Platform', manufacturer: 'VMware, Inc.', CloudInfo: { instance_id: test_vm_bios_id, provider: 'VMWARE_VCENTER' } })
              sc_agent = create_scan_agent('windows', nil, true)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              ci  = Cmdb::ConfigItem.find_by(name: scan_agent_payload['items'][0][:Device][:name])
              expect(sc_agent.reload.config_item_id).to be_eql ci.id
              expect(ci.cmdb_ci_level_1_field.safe_send(Cmdb::CiLevel_1Field.compute_provider_type_field)).to be_eql('VMWARE VCENTER')
              ci.destroy
            end

            it 'should update asset found by serial number' do
              test_asset_name = "aws_#{Time.now.to_i}"
              serial_number = "sno_#{Time.zone.now}"
              compute_aws_asset = create_config_item({ 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::Probe', 'level_field_attributes': { "serial_number_#{@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id}": serial_number } })
              add_device_payload = discovery_device_data({ name: test_asset_name, serial_number: serial_number, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: '', provider: '' }, 'Softwares': { applications: [{ 'softwareLocation': '', 'softwarePublisher': 'Amazon Web Services', 'softwareName': 'Amazon EC2Launch', 'softwareInstallDate': '20230315', 'softwareVersion': '2.0.1245.0', 'operatingSystem': 'false'}, { 'softwareLocation': '', 'softwarePublisher': 'ifm electronic', 'softwareName': 'ifm moneo timeseries store', 'softwareInstallDate': '20231220', 'softwareVersion': '2.3.0', 'operatingSystem': 'false'}]} })
              sc_agent = create_scan_agent('windows', nil, true)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: add_device_payload
              expect(compute_aws_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).to be_eql('Microsoft Windows 10 Enterprise')
              expect(compute_aws_asset.application_installations.count).to be > 0
              compute_aws_asset.destroy
            end

            it "should not throw exception when the level_1 field association of config item do not exists" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @aws_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@aws_vm_type.parent_ci_type}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' } })
              cloud_ci = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', cloud_ci)
              @request.headers['AccessKey'] = sc_agent.access_key
              cloud_ci.cmdb_ci_level_1_field.destroy # Helps to remove association between ConfigItem and Level1Field
              expect { post :add_device, params: scan_agent_payload }.not_to raise_error
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(cloud_ci.reload.application_installations.count).to be > 0
              expect(cloud_ci.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.vm_os_name_field)).to be_nil
              expect(sc_agent.reload.config_item_id).to be_eql cloud_ci.id
              cloud_ci.destroy
            end

            it "should not throw exception when the level_2 field association of config item do not exists" do
              test_asset_name, test_asset_item_id = "Test-Vmware-asset-#{Time.now.to_i}", "i-#{Time.now.to_i}"
              vmware_asset_data = { 'name': test_asset_name, 'ci_type_id': @vmware_vcenter_vm_type.id, 'author_type': 'Cmdb::VMwareVCenterDiscovery', 'level_field_attributes': { "item_id_#{@vmware_vcenter_vm_type.parent_ci_type}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, serial_number: 'sno1x2y3z-vmwarevcenter', model: 'VMware Virtual Platform', manufacturer: 'VMware, Inc.', CloudInfo: { instance_id: test_asset_item_id, provider: 'VMWARE_VCENTER' } })
              cloud_ci = create_config_item(vmware_asset_data)
              sc_agent = create_scan_agent('windows', cloud_ci)
              @request.headers['AccessKey'] = sc_agent.access_key
              cloud_ci.cmdb_ci_level_2_field.destroy # Helps to remove association between ConfigItem and Level2Field
              expect { post :add_device, params: scan_agent_payload }.not_to raise_error
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_body = JSON.parse(response.body)
              expect(response_body['success']).to be_eql true
              expect(cloud_ci.reload.application_installations.count).to be > 0
              expect(cloud_ci.cmdb_ci_level_2_field.read_attribute(Cmdb::CiLevel_2Field.vcenter_vm_bios_uuid_field)).to be_nil
              expect(sc_agent.reload.config_item_id).to be_eql cloud_ci.id
              cloud_ci.destroy
            end

            it "should not throw exception when the level_1 field association of config item do not exist for compute asset" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_aws_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@aws_vm_type.parent_ci_type}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'AWS' } })
              cloud_ci = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', cloud_ci)
              @request.headers['AccessKey'] = sc_agent.access_key
              cloud_ci.cmdb_ci_level_1_field.destroy # Helps to remove association between ConfigItem and Level1Field
              expect { post :add_device, params: scan_agent_payload }.not_to raise_error
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              expect(cloud_ci.reload.application_installations.count).to be > 0
              expect(cloud_ci.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.compute_item_id_field)).to be_eql(scan_agent_payload["items"].first[:CloudInfo][:instance_id])
              expect(sc_agent.reload.config_item_id).to be_eql cloud_ci.id
              cloud_ci.destroy
            end

            it "should not throw exception when the level_3 field association of config item do not exist for compute asset" do
              test_asset_name, test_asset_item_id = "Test-Vmware-asset-#{Time.now.to_i}", "i-#{Time.now.to_i}"
              vmware_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_vmware_vcenter_vm_type.id, 'author_type': 'Cmdb::VMwareVCenterDiscovery', 'level_field_attributes': { "item_id_#{@vmware_vcenter_vm_type.parent_ci_type}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, serial_number: 'sno1x2y3z-vmwarevcenter', model: 'VMware Virtual Platform', manufacturer: 'VMware, Inc.', CloudInfo: { instance_id: test_asset_item_id, provider: 'VMWARE_VCENTER' } })
              cloud_ci = create_config_item(vmware_asset_data)
              sc_agent = create_scan_agent('windows', cloud_ci)
              @request.headers['AccessKey'] = sc_agent.access_key
              cloud_ci.cmdb_ci_level_3_field.destroy # Helps to remove association between ConfigItem and Level2Field
              expect { post :add_device, params: scan_agent_payload }.not_to raise_error
              expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
              response_body = JSON.parse(response.body)
              expect(response_body['success']).to be_eql true
              expect(cloud_ci.reload.application_installations.count).to be > 0
              expect(cloud_ci.cmdb_ci_level_3_field.read_attribute(Cmdb::CiLevel_3Field.compute_vcenter_vm_bios_uuid_field)).to be_eql(scan_agent_payload["items"].first[:CloudInfo][:instance_id])
              expect(sc_agent.reload.config_item_id).to be_eql cloud_ci.id
              cloud_ci.destroy
            end

            it "should not process asset when workspace is archived" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_vmware_vcenter_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'VMWARE_VCENTER' } })
              aws_asset = create_config_item(aws_asset_data)
              sc_agent = create_scan_agent('windows', aws_asset)
              allow_any_instance_of(Workspace).to receive(:archived?).and_return(true)
              expect(Rails.logger).to receive(:error).with(/Could not update archived ci #{aws_asset.id} through discovery for account/)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              expect(aws_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).not_to be_eql('Microsoft Windows 10 Enterprise')
              aws_asset.destroy
            end

            it "should not process asset when asset is deleted" do
              test_asset_name, test_asset_item_id = "Test_Cloud_asset_#{Time.now.to_i}", "i-#{Time.now.to_i}"
              aws_asset_data = { 'name': test_asset_name, 'ci_type_id': @compute_vmware_vcenter_vm_type.id, 'author_type': 'Itil::ScanAgent', 'level_field_attributes': { "item_id_#{@computer.id}": test_asset_item_id } }
              scan_agent_payload = discovery_device_data({ name: test_asset_name, OperatingSystem: { os_version: '10.0.19042', os: 'Microsoft Windows 10 Enterprise'}, CloudInfo: { instance_id: test_asset_item_id, provider: 'VMWARE_VCENTER' } })
              aws_asset = create_config_item(aws_asset_data)
              aws_asset.deleted = true
              aws_asset.save
              sc_agent = create_scan_agent('windows', aws_asset)
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: scan_agent_payload
              expect(aws_asset.reload.cmdb_ci_level_1_field.read_attribute(Cmdb::CiLevel_1Field.operating_system_field)).not_to be_eql('Microsoft Windows 10 Enterprise')
              aws_asset.destroy
            end

            it 'should not update the asset via cloud discovery if the asset is deactivated' do
              ci = create_config_item(@cloud_ci_data.merge({deleted: true}))
              sc_agent = create_scan_agent('windows', nil, true)
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'AWS Cloud Discovery'}}]})
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: @cloud_add_device_data
              expect(sc_agent.config_item_id).to be_nil
              trend_count = Itil::ScanAgentDataTrend.count
              expect(trend_count).to be_eql(1)
              ci.destroy
            end

            it 'should nullify config item id in scan agent if associated cloud vm asset is hard deleted' do
              ci = create_config_item(@cloud_ci_data)
              sc_agent = create_scan_agent('windows', ci)
              ci.destroy
              expect(sc_agent.reload.config_item_id).to be_nil
            end

            it 'should find the cloud vm asset and update software details via cloud_discovery' do
              ci = create_config_item(@cloud_ci_data)
              sc_agent = create_scan_agent('windows', nil, true)
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'AWS Cloud Discovery'}}]})
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: @cloud_add_device_data
              expect(sc_agent.reload.config_item.id).to be_eql ci.id
              expect(ci.reload.name).not_to be_eql @cloud_add_device_data['items'][0][:Device][:name]
              expect(ci.application_installations.count).to be > 0
              ci.destroy
            end

            it 'should remove application from the device installations if the application is not present in payload' do
              ci = create_config_item(@cloud_ci_data)
              sc_agent = create_scan_agent('windows', ci)
              app = add_software_to_computer(ci.id)
              @request.headers['AccessKey'] = sc_agent.access_key
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'AWS Cloud Discovery'}}]})
              post :add_device, params: @cloud_add_device_data
              expect(ci.application_installations.collect(&:application_id)).not_to include(app.id)
              ci.destroy
            end

            it 'should add new application received in the payload as device installations' do
              ci = create_config_item(@cloud_ci_data)
              sc_agent = create_scan_agent('windows', ci)
              add_software_to_computer(ci.id)
              @request.headers['AccessKey'] = sc_agent.access_key
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'AWS Cloud Discovery'}}]})
              post :add_device, params: @cloud_add_device_data
              app = @account.cmdb_applications.find_by(name: @cloud_add_device_data['items'][0][:Softwares][:applications].first[:softwareName])
              expect(ci.application_installations.collect(&:application_id)).to include(app.id)
              ci.destroy
            end

            it 'should update the device installation details when new information are received in the payload' do
              ci = create_config_item(@cloud_ci_data)
              sc_agent = create_scan_agent('windows', ci)
              app = add_software_to_computer(ci.id)
              app.author_type = Cmdb::Application::AUTHOR_TYPE[:asset_discovery]
              app.save
              @request.headers['AccessKey'] = sc_agent.access_key
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'AWS Cloud Discovery'}}]})
              updated_version = '12.34.56'
              duplicated_data = @cloud_add_device_data.deep_dup
              duplicated_data['items'][0][:Softwares][:applications] << { 'softwareLocation': '', 'softwarePublisher': '', 'softwareName': app.name, 'softwareInstallDate': '', 'softwareVersion': updated_version, 'operatingSystem': 'false' }
              post :add_device, params: duplicated_data
              app_installation = ci.application_installations.find_by(application_id: app.id)
              expect(app_installation.application_version).to be_eql updated_version
              ci.destroy
            end

            it 'should nullify publisher information if the received payload has - as publisher value' do
              ci = create_config_item(@cloud_ci_data)
              sc_agent = create_scan_agent('windows', ci)
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: { 'display_name' => 'AWS Cloud Discovery' }}]})
              @request.headers['AccessKey'] = sc_agent.access_key
              cloud_dup_data = @cloud_add_device_data.deep_dup
              cloud_dup_data['items'][0][:Softwares][:applications] << {softwareLocation: 'C:', softwareName: 'Test publisher', softwareInstallDate: '20210505', softwarePublisher: '-', softwareVersion: ''}
              post :add_device, params: cloud_dup_data
              expect(ci.reload.name).not_to be_eql cloud_dup_data['items'][0][:Device][:name] # through cloud discovery flow asset will not be updated
              expect(ci.application_installations.count).to be > 0
              app = Cmdb::Application.find_by(name: 'Test Publisher')
              expect(app.manufacturer_id).to be_nil
              ci.destroy
            end

            it 'should send no retry response when the app is not installed' do
              sc_agent = create_scan_agent('windows', nil, true)
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'dummy app'}}]})
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: @cloud_add_device_data
              ci = @account.config_items.find_by(name: @cloud_add_device_data['items'][0][:Device][:name])
              expect(ci.ci_type.id).to be_eql @compute_aws_vm_type.id
              ci.destroy
              expect(response).to be_successful
              response_body = JSON.parse(response.body)
              expect(response_body['success']).to be_eql true
              expect(response_body['retry']).to be_eql 'no_retry'
            end

            it 'should send no retry response for cloud asset discovery if asset is found' do
              ci = create_config_item(@cloud_ci_data)
              sc_agent = create_scan_agent('windows', nil, true)
              allow_any_instance_of(Cmdb::Client::CloudVirtualAssetDiscovery).to receive(:installed_mkp_apps).and_return({installed_mkp_apps: [{extension_details: {'display_name' => 'AWS Cloud Discovery'}}]})
              @request.headers['AccessKey'] = sc_agent.access_key
              post :add_device, params: @cloud_add_device_data
              expect(sc_agent.reload.config_item.id).to be_eql ci.id
              expect(ci.reload.name).not_to be_eql @cloud_add_device_data['items'][0][:Device][:name]
              expect(ci.application_installations.count).to be > 0
              ci.destroy
              expect(response).to be_successful
              response_body = JSON.parse(response.body)
              expect(response_body['success']).to be_eql true
              expect(response_body['retry']).to be_eql 'no_retry'
            end
          end
        end
      end

      describe '#add_device to track managed assets count', :sidekiq_testing_inline do
        before_all do
          @redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
          @ci_name = "Assets-Redis-Count-#{rand(1000)}"
          @add_device_data = {'items' => [{'Device' => {'uuid' => '51A16DA9-D10D-5C66-856C-B7D98A333EA4', 'serial_number' => @scan_agent.serial_number, 'model' => 'MacBookPro11,4', 'manufacturer' => 'Apple Inc.', 'type' => 'Laptop', 'name' => @ci_name}, 'AuditInfo' => {'last_scan_time' => '1501484713000', 'last_scan_status' => '0', 'last_successful_audit_time' => '1501484713000'}, 'Components' => {'logical_drive' => [{'drive_name' => '/', 'file_type' => '-', 'capacity' => '232', 'drive_type' => '-', 'free_space' => '63'}, {'drive_name' => '/dev', 'file_type' => '-', 'capacity' => '0', 'drive_type' => '-', 'free_space' => '0'}, {'drive_name' => '/net', 'file_type' => '-', 'capacity' => '0', 'drive_type' => '-', 'free_space' => '0'}, {'drive_name' => '/home', 'file_type' => '-', 'capacity' => '0', 'drive_type' => '-', 'free_space' => '0'}], 'processor' => [{'model' => 'Intel(R) Core(TM) i7-4770HQ CPU @ 2.20GHz', 'manufacturer' => 'GenuineIntel', 'no_of_cores' => '4', 'cpu_speed' => '2.2 GHz'}], 'network_adapter' => [{'nic' => '4c:32:75:9f:bb:b7', 'mac_address' => '4c:32:75:9f:bb:b7', 'ip_addr' => '192.168.57.91', 'dhcp_enabled' => '-'}, {'nic' => '06:7e:4c:1e:ed:10', 'mac_address' => '06:7e:4c:1e:ed:10', 'ip_addr' => 'fe80::47e:4cff:fe1e:ed10%awdl0', 'dhcp_enabled' => '-'}], 'memory' => [{'speed' => '1600 MHz', 'capacity' => '8', 'socket' => '0/DIMM0', 'memory_type' => 'DDR3'}, {'speed' => '1600 MHz', 'capacity' => '8', 'socket' => '1/DIMM0', 'memory_type' => 'DDR3'}]}, 'ComputerInfo' => {'bios' => '-', 'total_virtual_memory' => '2', 'total_physical_memory' => '16'}, 'OperatingSystem' => {'os_version' => '10.12.2', 'os' => 'Mac OS X'}, 'Softwares' => {'applications' => [{'softwareLocation' => '/Users/user/Library/Printers/192.168.0.27.app', 'softwarePublisher' => '-', 'softwareName' => '192.168.0', 'softwareInstallDate' => '-', 'softwareVersion' => '12', 'operatingSystem' => 'false'}, {'softwareLocation' => '/Users/user/Desktop/mskarthick/Library/Application Support/Google/Chrome/Default/Web Applications/_crx_clgddkicplcbgjfobecebadodeggpghp/Default clgddkicplcbgjfobecebadodeggpghp.app', 'softwarePublisher' => '-', 'softwareName' => '2048', 'softwareInstallDate' => '-', 'softwareVersion' => '42.0.2311.135', 'operatingSystem' => 'false'}, {'softwareLocation' => '/System/Library/PrivateFrameworks/AOSKit.framework/Versions/A/Helpers/AOSHeartbeat.app', 'softwarePublisher' => '-', 'softwareName' => 'AOSHeartbeat', 'softwareInstallDate' => '-', 'softwareVersion' => '1.07', 'operatingSystem' => 'false'}]}}], 'scan_agent' => {}}
          @account.config_items.find_by(name: @ci_name)&.destroy
        end

        before :each do
          @sc_agent = create_scan_agent('windows', nil, true)
          @account.itil_vendors.where(name: ['Apple Inc.', 'GenuineIntel']).destroy_all
          @account.cmdb_contracts.destroy_all
          @account.cmdb_applications.destroy_all
        end

        after :each do
          remove_others_redis_key(@redis_key)
          @sc_agent.destroy
          @account.config_items.find_by(name: @ci_name)&.destroy
        end

        it 'should set the total count in the redis key if not exists' do
          @request.headers['AccessKey'] = @sc_agent.access_key
          remove_others_redis_key(@redis_key)
          previous_managed_assets_count = @account.itil_subscription&.total_managed_assets&.to_i
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = @account.config_items.find_by(name: @ci_name)
          expect(ci).not_to be_nil
          expected_count = previous_managed_assets_count + 1
          expect(get_others_redis_key(@redis_key).to_i).to be_eql expected_count
        end

        it 'should set the total count in the redis key if not exists for trial account' do
          @request.headers['AccessKey'] = @sc_agent.access_key
          remove_others_redis_key(@redis_key)
          previous_managed_assets_count = @account.itil_subscription&.total_managed_assets&.to_i
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = @account.config_items.find_by(name: @ci_name)
          expect(ci).not_to be_nil
          expected_count = previous_managed_assets_count + 1
          expect(get_others_redis_key(@redis_key).to_i).to be_eql expected_count
        end

        it 'should increment the managed assets count in redis on creating a chargeable asset' do
          @request.headers['AccessKey'] = @sc_agent.access_key
          set_others_redis_key(@redis_key, rand(1...10), false)
          previous_managed_assets_count = get_others_redis_key(@redis_key).to_i
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = @account.config_items.find_by(name: @ci_name)
          expect(ci).not_to be_nil
          expected_count = previous_managed_assets_count + 1
          expect(get_others_redis_key(@redis_key).to_i).to be_eql expected_count
        end

        it 'should decrement the managed assets count on destroying a chargeable asset' do
          @request.headers['AccessKey'] = @sc_agent.access_key
          set_others_redis_key(@redis_key, rand(1...10), false)
          previous_managed_assets_count = get_others_redis_key(@redis_key).to_i
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = @account.config_items.find_by(name: @ci_name)
          expect(ci).not_to be_nil
          ci.destroy
          expect(get_others_redis_key(@redis_key).to_i).to be_eql previous_managed_assets_count
        end

        it 'should disable the asset and save when the managed asset limit is reached' do
          @request.headers['AccessKey'] = @sc_agent.access_key
          set_others_redis_key(@redis_key, @account.itil_subscription.asset_limit, false)
          allow_any_instance_of(Cmdb::ConfigItem).to receive(:set_disabled_attr).and_return(true)
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = @account.config_items.find_by(name: @ci_name)
          expect(ci).not_to be_nil
          expect(ci.disabled).to be_eql true
        end

        it 'should create assets exceeding subscription asset limit for trial accounts ' do
          @request.headers['AccessKey'] = @sc_agent.access_key
          asset_limit = @account.itil_subscription.asset_limit.to_i
          set_others_redis_key(@redis_key, asset_limit, false)
          allow_any_instance_of(Cmdb::ConfigItem).to receive(:set_disabled_attr).and_return(true)
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = @account.config_items.find_by(name: @ci_name)
          expect(ci).not_to be_nil
          expect(ci.disabled).to be_eql false
          expect(get_others_redis_key(@redis_key).to_i).to be_eql asset_limit + 1
        end

        it 'should not create assets exceeding the max cap fo for trial accounts' do
          @request.headers['AccessKey'] = @sc_agent.access_key
          set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT, false)
          # to capture in LUA
          allow_any_instance_of(Cmdb::ConfigItem).to receive(:set_disabled_attr).and_return(true)
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = @account.config_items.find_by(name: @ci_name)
          expect(ci).not_to be_nil
          expect(ci.disabled).to be_eql true
          expect(get_others_redis_key(@redis_key).to_i).to be_eql Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT
        end

        it 'should not create assets exceeding the max cap for unlimited asset plan' do
          @request.headers['AccessKey'] = @sc_agent.access_key
          set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT, false)
          allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(true)
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = @account.config_items.find_by(name: @ci_name)
          expect(ci).not_to be_nil
          expect(ci.disabled).to be_eql true
          expect(get_others_redis_key(@redis_key).to_i).to be_eql Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT
        end

        it 'should increment managed assets count on updating a manually created asset via discovery' do
          ci = create_config_item({
              name: @ci_name,
              ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id,
              level_field_attributes: { "serial_number_#{Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]].id}": @add_device_data['items'][0]['Device']['serial_number'] },
              author_type: 'User'
            })
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
          prev_managed_assets_count = @account.itil_subscription.total_managed_assets
          set_others_redis_key(@redis_key, prev_managed_assets_count, false)
          @request.headers['AccessKey'] = @sc_agent.access_key
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = ci.reload
          expect(ci.last_updated_source_id).to be_eql @sc_agent.id
          expect(get_others_redis_key(@redis_key).to_i).to be_eql prev_managed_assets_count + 1
        end

        it 'should restore the disabled asset and increment the key when asset limit is available' do
          ci = create_config_item({
            name: @ci_name,
            ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id,
            level_field_attributes: { "serial_number_#{Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]].id}": @add_device_data['items'][0]['Device']['serial_number'] },
            author_type: 'Itil::Probe'
          })
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
          set_others_redis_key(@redis_key, @account.itil_subscription.asset_limit, false) # to disable the asset
          ci.disabled = true
          ci.save
          prev_managed_assets_count = @account.itil_subscription.total_managed_assets
          set_others_redis_key(@redis_key, prev_managed_assets_count, false)
          @request.headers['AccessKey'] = @sc_agent.access_key
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = ci.reload
          expect(ci.last_updated_source_id).to be_eql @sc_agent.id
          expect(ci.disabled).to be_falsey
          expect(get_others_redis_key(@redis_key).to_i).to be_eql prev_managed_assets_count + 1
        end

        it 'should not restore the disabled asset if asset limit is not available' do
          ci = create_config_item({
            name: @ci_name,
            ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id,
            level_field_attributes: { "serial_number_#{Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]].id}": @add_device_data['items'][0]['Device']['serial_number'] },
            author_type: 'Itil::Probe'
          })
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
          allow_any_instance_of(Itil::ItilSubscription).to receive(:asset_limit_reached?).and_return(true)
          ci.disabled = true
          ci.save
          @request.headers['AccessKey'] = @sc_agent.access_key
          post :add_device, params: @add_device_data
          expect(response).to be_successful
          ci = ci.reload
          expect(ci.last_updated_source_id).to be_eql @sc_agent.id
          expect(ci.disabled).to be_truthy
        end
      end

      describe '#add_device for Citrix VM discovery', :sidekiq_testing_inline do
        before_all do
          @hardware_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]]
          @laptop_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]]
          @citrix_ci_data = discovery_device_data({ serial_number: 'SERNOCITRIX0012', name: 'Citrix-Asset', type: 'Laptop', model: 'Dell 15.14', manufacturer: 'Dell, Inc.', CloudInfo: { provider: 'CITRIX' } })
        end

        before :each do
          @sc_agent = create_scan_agent('windows', nil, true)
          @asset_by_name = create_config_item({ name: 'Citrix-Asset', ci_type_id: @laptop_ci_type.id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": Faker::Lorem.characters(number: 10) } })
          @request.headers['AccessKey'] = @sc_agent.access_key
        end

        after :each do
          @sc_agent.destroy
          @asset_by_name.destroy
        end

        it 'should match by display name for citrix VM if update_serial_no_citrix' do
          # whenever the serial number is changed in the machine, the agent will do a re-register.
          @request.headers['AccessKey'] = nil
          @sc_agent.update!(config_item_id: @asset_by_name.id)
          post :register, params: {'serial_number' => @citrix_ci_data["items"][0][:Device][:serial_number], 'version' => '2.15.0', 'type' => 'windows'}
          @new_sc_agent = Account.current.scan_agents.where({serial_number: @citrix_ci_data["items"][0][:Device][:serial_number]}).last
          @request.headers['AccessKey'] = @new_sc_agent.access_key
          post :add_device, params: @citrix_ci_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@new_sc_agent.reload.config_item_id).to be_eql @asset_by_name.id
          expect(@asset_by_name.reload.serial_number).to be_eql @citrix_ci_data['items'].last[:Device][:serial_number]
          @new_sc_agent.destroy
        end

        it 'should match by serial number of associated citrix asset if update_serial_no_citrix' do
          # formatted the citrix machine and reboot the same and install a fresh agent case.
          @request.headers['AccessKey'] = nil
          @sc_agent.update!(config_item_id: @asset_by_name.id)
          ci_dup_data = @citrix_ci_data.deep_dup
          ci_dup_data["items"][0][:Device][:serial_number] = @asset_by_name.serial_number
          ci_dup_data["items"][0][:Device][:name] = 'Citrix-Asset-Name-Changed'
          post :register, params: {'serial_number' => ci_dup_data["items"][0][:Device][:serial_number], 'version' => '2.15.0', 'type' => 'windows'}
          @new_sc_agent = Account.current.scan_agents.where({serial_number: ci_dup_data["items"][0][:Device][:serial_number]}).last
          @request.headers["AccessKey"] = @new_sc_agent.access_key
          post :add_device, params: ci_dup_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@asset_by_name.reload.name).to be_eql ci_dup_data['items'].last[:Device][:name]
          expect(@asset_by_name.reload.last_updated_source_id).to be_eql(@new_sc_agent.reload.id)
          @new_sc_agent.destroy
        end

        it 'should update serial_number of associated asset if the machine is citrix' do
          @sc_agent.update({ config_item_id: @asset_by_name.id, ci_display_id: @asset_by_name.display_id })
          ci_dup_data = @citrix_ci_data.deep_dup
          post :add_device, params: ci_dup_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@asset_by_name.reload.serial_number).to be_eql @citrix_ci_data['items'].last[:Device][:serial_number]
        end

        it 'should not update serial_number of associated asset if the machine is not citrix' do
          @sc_agent.update({ config_item_id: @asset_by_name.id, ci_display_id: @asset_by_name.display_id })
          ci_dup_data = @citrix_ci_data.deep_dup
          ci_dup_data['items'][0].delete(:CloudInfo)
          post :add_device, params: ci_dup_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@asset_by_name.reload.serial_number).not_to be_eql @citrix_ci_data['items'].last[:Device][:serial_number]
        end

        it 'should follow hardware discovery for citrix provider in the payload' do
          ci_dup_data = @citrix_ci_data.deep_dup
          ci_dup_data['items'][0][:CloudInfo][:instance_id] = 'SDFMDLS-R223232D'
          post :add_device, params: ci_dup_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@sc_agent.reload.config_item_id).to be_eql @asset_by_name.id
          expect(@asset_by_name.reload.serial_number).to be_eql @citrix_ci_data['items'].last[:Device][:serial_number]
        end

        it 'should match by serial number for citrix VM if update_serial_no_citrix feature is disabled' do
          asset_by_sno = create_config_item({ ci_type_id: @laptop_ci_type.id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": 'SERNOCITRIX0012' } })
          post :add_device, params: @citrix_ci_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@sc_agent.reload.config_item_id).to be_eql asset_by_sno.id
          asset_by_sno.destroy
        end

        it 'should match by serial number for other machines if update_serial_no_citrix is enabled but provider is not citrix' do
          ci_dup_data = @citrix_ci_data.deep_dup
          ci_dup_data['items'][0].delete(:CloudInfo)
          asset_by_sno = create_config_item({ ci_type_id: @laptop_ci_type.id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}": 'SERNOCITRIX0012' } })
          post :add_device, params: ci_dup_data
          expect(JSON.parse(response.body)['success']).to be_eql true
          expect(@sc_agent.reload.config_item_id).to be_eql asset_by_sno.id
          asset_by_sno.destroy
        end
      end

      describe 'asset_discovery_reconcile_v2', :sidekiq_testing_inline do
        before_all do
          @hardware_ci_type = Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:hardware]]
          @asset_params = discovery_device_data({ serial_number: 'SERNOADRVFIP01', type: 'Laptop'})
          @vmware_ci_data = discovery_device_data({ serial_number: 'VMware-56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f', name: 'VmWare-Asset', type: 'Server', model: 'VMware Virtual Platform', manufacturer: 'VMware, Inc.' })
          @citrix_vm_ci_data = discovery_device_data({ serial_number: '56 4d 72 1c 57 35 2b 07-7c 74 89 33 8c 8a a7 2f', name: 'VirtualAsset', type: 'Server', model: 'Virtual Machine', manufacturer: '' })
        end

        before :each do
          @reconcile_asset = create_config_item({ ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}" => @asset_params['items'][0][:Device][:serial_number] } })
          @scan_agent = create_scan_agent('windows', @reconcile_asset, false, @reconcile_asset.serial_number)
        end

        after :each do
          @reconcile_asset.destroy
          @scan_agent.destroy
        end

        it 'should update scan agent discovery assets by matching serial number - re-register in same machine case' do
          # When machine is formatted and install the agent again, in application side the older scan_agent entry is still alive case.
          @request.headers['AccessKey'] = nil
          post :register, params: {'serial_number' => @asset_params['items'][0][:Device][:serial_number], 'version' => '2.15.0', 'type' => 'windows'}
          new_sc_agent = Account.current.scan_agents.where({serial_number: @asset_params['items'][0][:Device][:serial_number]}).last
          @request.headers['AccessKey'] = new_sc_agent.access_key
          post :add_device, params: @asset_params
          expect(JSON.parse(response.body)['success']).to be_eql true
          new_asset = Cmdb::ConfigItem.find_by(name: @asset_params['items'][0][:Device][:name])
          expect(new_asset.id).to be_eql(@reconcile_asset.id)
          expect(new_sc_agent.reload.config_item_id).to be_eql(new_asset.id)
          expect(@scan_agent.reload.config_item_id).to be_nil
          expect(new_asset.serial_number).to be_eql(@asset_params['items'][0][:Device][:serial_number])
          new_asset.destroy
          new_sc_agent.destroy
        end

        it 'should update scan agent discovery assets by matching name in case of empty serial number' do
          @request.headers['AccessKey'] = nil
          @reconcile_asset.update({ name: @asset_params['items'][0][:Device][:name], level_field_attributes: { "serial_number_#{@hardware_ci_type.id}" => '' } })
          post :register, params: {'serial_number' => @asset_params['items'][0][:Device][:serial_number], 'version' => '2.15.0', 'type' => 'windows'}
          new_sc_agent = Account.current.scan_agents.where({serial_number: @asset_params['items'][0][:Device][:serial_number]}).last
          @request.headers['AccessKey'] = new_sc_agent.access_key
          post :add_device, params: @asset_params
          expect(JSON.parse(response.body)['success']).to be_eql true
          new_asset = Cmdb::ConfigItem.where({name: @asset_params['items'][0][:Device][:name]}).last
          expect(new_asset.id).to be_eql(@reconcile_asset.id)
          expect(new_sc_agent.reload.config_item_id).to be_eql(new_asset.id)
          expect(@scan_agent.reload.config_item_id).to be_nil
          expect(new_asset.serial_number).to be_eql(@asset_params['items'][0][:Device][:serial_number])
          new_asset.destroy
          new_sc_agent.destroy
        end

        it 'should update scan agent discovered assets by matching name when both serial number is empty' do
          # both serial number means, the serial number of the matching asset and the serial number in incoming params are both empty.
          asset_params_dup = @asset_params.deep_dup
          asset_params_dup['items'][0][:Device][:serial_number] = ''
          @request.headers['AccessKey'] = nil
          @reconcile_asset.update({ name: asset_params_dup['items'][0][:Device][:name], level_field_attributes: { "serial_number_#{@hardware_ci_type.id}" => '' } })
          post :register, params: {'serial_number' => asset_params_dup['items'][0][:Device][:serial_number], 'version' => '2.15.0', 'type' => 'windows'}
          new_sc_agent = Account.current.scan_agents.where({serial_number: nil}).last
          @request.headers['AccessKey'] = new_sc_agent.access_key
          post :add_device, params: asset_params_dup
          expect(JSON.parse(response.body)['success']).to be_eql true
          new_asset = new_sc_agent.reload.config_item
          expect(new_asset.id).to be_eql(@reconcile_asset.id)
          expect(new_sc_agent.reload.config_item_id).to be_eql(new_asset.id)
          expect(@scan_agent.reload.config_item_id).to be_nil
          expect(new_asset.serial_number).to be_nil
          new_asset.destroy
          new_sc_agent.destroy
        end

        it 'should not update non vm asset for scan agent discovered asset matched by name' do
          # match by name will not applicable for non virtual asset, in that case a duplicate asset will be created.
          # non virtual asset refers all the assets apart from the supported virtual asset such as Citrix, VMWare, AWS and Azure VMs.
          @request.headers['AccessKey'] = nil
          asset_params_dup = @asset_params.deep_dup
          asset_hash = {
            name: @reconcile_asset.name,
            serial_number: 'MATCHBYNAMENONVMSNO01',
            model: 'Dell 15.14',
            manufacturer: 'Dell, Inc.'
          }
          asset_params_dup['items'][0][:Device].merge!(asset_hash)
          post :register, params: {'serial_number' => asset_params_dup['items'][0][:Device][:serial_number], 'version' => '2.15.0', 'type' => 'windows'}
          new_sc_agent = Account.current.scan_agents.where({serial_number: asset_params_dup['items'][0][:Device][:serial_number]}).last
          @request.headers['AccessKey'] = new_sc_agent.access_key
          post :add_device, params: asset_params_dup
          expect(JSON.parse(response.body)['success']).to be_eql true
          new_asset = Cmdb::ConfigItem.where({name: asset_params_dup['items'][0][:Device][:name]}).last
          expect(new_asset.id).not_to be_eql(@reconcile_asset.id)
          expect(new_sc_agent.reload.config_item_id).to be_eql(new_asset.id)
          expect(@scan_agent.reload.config_item_id).to be_eql(@reconcile_asset.id)
          new_asset.destroy
          new_sc_agent.destroy
        end

        it 'should update vmware asset for scan agent discovered asset matched by name if update_serial_no_citrix or vm_update_using_name enabled' do
          @request.headers['AccessKey'] = nil
          vmware_ci_data_dup = @vmware_ci_data.deep_dup
          vmware_ci_data_dup['items'][0][:Device][:serial_number] = 'MATCHBYNAMEVMSNO01'
          vmware_ci_data_dup['items'][0][:Device][:name] = @reconcile_asset.name
          post :register, params: {'serial_number' => vmware_ci_data_dup['items'][0][:Device][:serial_number], 'version' => '2.15.0', 'type' => 'windows'}
          new_sc_agent = Account.current.scan_agents.where({serial_number: vmware_ci_data_dup['items'][0][:Device][:serial_number]}).last
          @request.headers['AccessKey'] = new_sc_agent.access_key
          post :add_device, params: vmware_ci_data_dup
          expect(JSON.parse(response.body)['success']).to be_eql true
          match_by_name_assets = Cmdb::ConfigItem.where({name: vmware_ci_data_dup['items'][0][:Device][:name]})
          new_asset = match_by_name_assets.last
          expect(match_by_name_assets.count).to be_eql(1)
          expect(new_asset.id).to be_eql(@reconcile_asset.id)
          expect(new_asset.serial_number).to be_eql(vmware_ci_data_dup['items'][0][:Device][:serial_number])
          expect(new_sc_agent.reload.config_item_id).to be_eql(new_asset.id)
          expect(@scan_agent.reload.config_item_id).to be_nil
          new_asset.destroy
          new_sc_agent.destroy
        end

        it 'should update citrix vm asset for scan agent discovered asset matched by name if update_serial_no_citrix or vm_update_using_name enabled' do
          @request.headers['AccessKey'] = nil
          citrix_ci_data_dup = @citrix_vm_ci_data.deep_dup
          citrix_ci_data_dup['items'][0][:Device][:serial_number] = 'MATCHBYNAMEVMSNO01'
          citrix_ci_data_dup['items'][0][:Device][:name] = @reconcile_asset.name
          post :register, params: {'serial_number' => citrix_ci_data_dup['items'][0][:Device][:serial_number], 'version' => '2.15.0', 'type' => 'windows'}
          new_sc_agent = Account.current.scan_agents.where({serial_number: citrix_ci_data_dup['items'][0][:Device][:serial_number]}).last
          @request.headers['AccessKey'] = new_sc_agent.access_key
          post :add_device, params: citrix_ci_data_dup
          expect(JSON.parse(response.body)['success']).to be_eql true
          match_by_name_assets = Cmdb::ConfigItem.where({name: citrix_ci_data_dup['items'][0][:Device][:name]})
          new_asset = match_by_name_assets.last
          expect(match_by_name_assets.count).to be_eql(1)
          expect(new_asset.id).to be_eql(@reconcile_asset.id)
          expect(new_asset.serial_number).to be_eql(citrix_ci_data_dup['items'][0][:Device][:serial_number])
          expect(new_sc_agent.reload.config_item_id).to be_eql(new_asset.id)
          expect(@scan_agent.reload.config_item_id).to be_nil
          new_asset.destroy
          new_sc_agent.destroy
        end

        it 'should update vm asset for scan agent discovered asset matched by asset type if update_serial_no_citrix or vm_update_using_name enabled' do
          @request.headers['AccessKey'] = nil
          citrix_ci_data_dup = @citrix_vm_ci_data.deep_dup
          citrix_ci_data_dup['items'][0][:Device][:serial_number] = 'MATCHBYNAMEVMSNO01'
          citrix_ci_data_dup['items'][0][:Device][:name] = @reconcile_asset.name
          citrix_ci_data_dup['items'][0][:Device][:type] = 'Laptop'
          reconcile_asset2 = create_config_item({ name: @reconcile_asset.name, ci_type_id: Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:desktop]].id, level_field_attributes: { "serial_number_#{@hardware_ci_type.id}" => 'MATCHBYNAMEVMSNO02' } })
          scan_agent2 = create_scan_agent('windows', reconcile_asset2, false, reconcile_asset2.serial_number)
          post :register, params: {'serial_number' => citrix_ci_data_dup['items'][0][:Device][:serial_number], 'version' => '2.15.0', 'type' => 'windows'}
          new_sc_agent = Account.current.scan_agents.where({serial_number: citrix_ci_data_dup['items'][0][:Device][:serial_number]}).last
          @request.headers['AccessKey'] = new_sc_agent.access_key
          post :add_device, params: citrix_ci_data_dup
          expect(JSON.parse(response.body)['success']).to be_eql true
          match_by_name_assets = Cmdb::ConfigItem.where({name: citrix_ci_data_dup['items'][0][:Device][:name]})
          new_asset = match_by_name_assets.detect { |asset| asset.ci_type_id == Cmdb::CiType.ci_types_by_ref_id_cache[Cmdb::CmdbConstants::CI_TYPES[:laptop]].id }
          expect(match_by_name_assets.count).to be_eql(2)
          expect(new_asset.id).to be_eql(@reconcile_asset.id)
          expect(new_asset.serial_number).to be_eql(citrix_ci_data_dup['items'][0][:Device][:serial_number])
          expect(new_sc_agent.reload.config_item_id).to be_eql(new_asset.id)
          expect(@scan_agent.reload.config_item_id).to be_nil
          expect(scan_agent2.reload.config_item_id).to be_eql(reconcile_asset2.id)
          new_asset.destroy
          new_sc_agent.destroy
        end
      end
    end

    describe '#update_status' do
      before do
        @account.reload
        @new_scan_agent = create_scan_agent
        @request.headers['AccessKey'] = @new_scan_agent.access_key
        @request.headers['HTTP_USER_AGENT'] = Cmdb::DiscoveryHelper::SCAN_AGENT_USER_AGENT
      end

      after :each do
        @new_scan_agent.config_item.destroy
        @new_scan_agent.destroy
      end

      it 'should update the uninstall triggered status (STATUS_CODE = 0) to the scan agent' do
        post :update_status, params: {status: 0 }
        expect(response).to be_successful
        JSON.parse(response.body)['success'].should be_eql true
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @new_scan_agent.id)
        expect(trend.version).to be_eql @new_scan_agent.version
      end

      it 'should update the uninstall triggered status (STATUS_CODE = 1) to the scan agent' do
        post :update_status, params: {status: 1 }
        expect(response).to be_successful
        JSON.parse(response.body)['success'].should be_eql true
      end

      it 'should fail the update status saying invalid status code' do
        post :update_status, params: {status: 2 }
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @new_scan_agent.id)
        error_msg = { action: :update_status, errors: 'Invalid Status Code' }
        expect(trend.last_error).to be_eql(error_msg.inspect)
        response.should be_discovery_response_with_success_and_errors success: false , errors: 'Invalid Status Code'
      end

      it 'should set the scan agent auto upgrade status to enabled' do
        post :update_status, params: { auto_upgrade_status: 'enabled' }
        expect(response).to be_successful
        JSON.parse(response.body)['success'].should be_eql true
      end

      it 'should set the scan agent auto upgrade status to disabled' do
        post :update_status, params: { auto_upgrade_status: 'disabled' }
        expect(response).to be_successful
        JSON.parse(response.body)['success'].should be_eql true
      end

      it 'should set the scan agent auto upgrade status to errored' do
        post :update_status, params: { auto_upgrade_status: 'errored' }
        expect(response).to be_successful
        JSON.parse(response.body)['success'].should be_eql true
      end
    end

    describe '#update_version' do
      ver = '2.0.0'
      before do
        @account.reload
        @request.headers['AccessKey'] = @scan_agent.access_key
      end

      it "should update the agent's version with passed value" do
        post :update_version, params: { version: ver }
        expect(response).to be_successful
        JSON.parse(response.body)['success'].should be_eql true
        @scan_agent.reload
        @scan_agent.version.should be_eql ver
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @scan_agent.id)
        expect(trend.version).to be_eql @scan_agent.version
      end

      it 'should bypass update agent version if no value passed' do
        @scan_agent.reload
        initial_version = @scan_agent.version
        post :update_version
        expect(response).to be_successful
        JSON.parse(response.body)['success'].should be_eql true
        @scan_agent.version.should be_eql initial_version
      end

      it 'should fail update agent if no access_key found' do
        @request.headers['AccessKey'] = nil
        post :update_version, params: { version: ver }
        expect(response).to be_successful
        response.body.should be_blank
        trend_count = Itil::ScanAgentDataTrend.count
        expect(trend_count).to be_eql(0)
      end
    end

    describe '#get_manifest' do
      it 'should get manifest file location for All Agents' do
        @request.headers['AccessKey'] = @scan_agent.access_key
        %w(windows linux mac).each do |os_type|
         get :"get_manifest#{(os_type == 'windows') ? '' : '_' + os_type}_agent"
         expect(response).to be_successful
         resp_json = JSON.parse(response.body)
         resp_json['success'].should be_eql true
         resp_url = resp_json['url'].split('?') # to split the manifest path & aws keys
         exptd_url = @controller.send(:manifest_s3_url, os_type).split('?') # to split the manifest path & aws keys
         resp_url.first.should be_eql exptd_url.first
       end
      end
    end

    describe '#log_crash' do
      before do
        @account.reload
        @request.headers['AccessKey'] = @scan_agent.access_key
      end

      it 'should log the agent crash report with the given Exception' do
        post :log_crash, params: { Exception: 'Something went wrong!' }
        expect(response).to be_successful
        JSON.parse(response.body)['success'].should be_eql true
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @scan_agent.id)
        expect(trend.crash_count).to be(1)
        expect(trend.crash_error).to be_eql('Something went wrong!')
      end

      it 'should log the agent crash report even if No Exception msg given' do
        post :log_crash
        expect(response).to be_successful
        JSON.parse(response.body)['success'].should be_eql true
      end
    end

    describe '#refresh_token' do
      before :each do
        @sc = create_scan_agent('windows')
        @sc.version = Cmdb::Discovery::Constants::AGENT_DISC_DOMAIN_VERSION
        @sc.save!
        @request.headers['AccessKey'] = @sc.access_key
      end

      it 'should return payload with all the necessary keys' do
        get :refresh_token
        response = JSON.parse(@response.body)
        expect(response.keys.count).to be_eql 5
        expect(response.keys).to be_eql %w(success account_full_domain portal_url registration_key access_key)
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @sc.id)
        expect(trend.version).to be_eql @sc.version
      end

      context 'advanced itam' do
        before(:each) do
          @account.reload
          @account.enable_itam_advanced!
        end

        after(:each) do
          @account.clear_itam_advanced!
        end

        it 'should return paylaod with message on advanced ITAM' do
          get :refresh_token
          response_body = JSON.parse(@response.body)
          expect(response_body).not_to be_nil
          expect(response_body['success']).to be_eql false
          expect(response_body['message']).to be_eql 'ITAM basic features are not accessible when ITAM advanced mode is enabled'
          expect(response_body['uninstall']).to be_eql true
        end
      end

      it 'should return success as false when error occured' do
        allow_any_instance_of(Account).to receive(:registration_key).and_raise(StandardError)
        get :refresh_token
        response = JSON.parse(@response.body)
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @sc.id)
        error_msg = { action: :refresh_token, errors: 'StandardError' }
        expect(trend.last_error).to be_eql(error_msg.inspect)
        expect(response.keys.count).to be_eql 2
        expect(response.keys).to be_eql %w(success message)
        expect(response['success']).to be_falsey
      end

      it 'should not create data trend if version is empty' do
        scan_agent = create_scan_agent
        scan_agent.update(version: nil)
        @request.headers['AccessKey'] = scan_agent.access_key
        allow_any_instance_of(Account).to receive(:registration_key).and_raise(StandardError)
        get :refresh_token
        expect(Itil::ScanAgentDataTrend.find_by(scan_agent_id: scan_agent.id)).to be_nil
      end

      it 'should not create data trend in case of exception' do
        allow_any_instance_of(Itil::ScanAgentDataTrend).to receive(:save).and_raise(StandardError)
        expect(Rails::logger).to receive(:error).with('Error in updating scan agent data trends: StandardError')
        get :refresh_token
        expect(Itil::ScanAgentDataTrend.find_by(scan_agent_id: @sc.id)).to be_nil
      end

      it 'should decode successfully with newer registration and access keys' do
        get :refresh_token
        response = JSON.parse(@response.body)
        expect(JWT.decode(response['registration_key'], @account.discovery_register_secret_cache(:agent))).not_to be_nil
        expect(JWT.decode(response['access_key'], @sc.access_key_secret)).not_to be_nil
      end

      it 'should successfully decode the registration key payload' do
        get :refresh_token
        response = JSON.parse(@response.body)
        registration_key_payload = JSON.parse(jwt_decode64(response['registration_key'].split('.')[1]))
        expect(registration_key_payload['account_id']).to be(@account.id)
        expect(registration_key_payload['account_full_domain']).to be_eql("https://#{@account.full_domain}")
        expect(registration_key_payload['portal_url']).not_to be_eql("https://#{@account.full_domain}")
      end

      it 'should respond with pod specific dicovery_uri' do
        current_pod = CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]
        get :refresh_token
        response = JSON.parse(@response.body)
        expect(response['portal_url']).to include(current_pod)
      end
    end

    describe '#download_latest' do

      it 'should download the latest version' do
        @request.headers['AccessKey'] = @scan_agent.access_key
        @scan_agent.update(os_type: 3, version: 1)
        @scan_agent.save
        get :download_latest
        expect(response).to be_successful
        @scan_agent.update(os_type: nil, version: nil)
        @scan_agent.save
      end
    end

    describe '#check_for_update' do

      it 'should return json with the version' do
        @request.headers['AccessKey'] = @scan_agent.access_key
        @scan_agent.update(os_type: 2, version: 1)
        @scan_agent.save
        get :check_for_update, format: 'json'
        expect(response).to be_successful
        expect(response.content_type).to eq 'application/json; charset=utf-8'
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @scan_agent.id, version: @scan_agent.version)
        expect(trend.version).to be_eql @scan_agent.version
        @scan_agent.update(os_type: nil, version: nil)
        @scan_agent.save
      end

      it 'should throw Exception when version is not provided' do
        @request.headers['AccessKey'] = @scan_agent.access_key
        get :check_for_update, format: 'json'
        expect(JSON.parse(response.body)['success']).to eq false
        trend = Itil::ScanAgentDataTrend.find_by(scan_agent_id: @scan_agent.id)
        error_msg = { action: :check_for_update, error_code: 203, errors: 'wrong constant name _AGENT_FOLDER' }
        expect(trend.last_error).to be_eql(error_msg.inspect)
      end

      it 'should not render anything when key is not provided' do
        @request.headers['RegistrationKey'] = nil
        get :check_for_update, format: 'json'
        expect(response.body).to eq ''
      end

      it 'should not be success when key is manipulated' do
        @request.headers['AccessKey'] = 'qw' + @scan_agent.access_key
        @scan_agent.os_type = 2
        @scan_agent.version = 1
        @scan_agent.save
        get :check_for_update, format: 'json'
        expect(response.body).to eq ''
      end
    end

    describe '#add_usage_data', :sidekiq_testing_inline do
      before_all do
        @first_day = (DateTime.now.utc - 20.days).strftime('%Y-%m-%d %H:%M:%S')
        @second_day = (DateTime.now.utc - 19.days).strftime('%Y-%m-%d %H:%M:%S')
        @third_day = (DateTime.now.utc - 18.days).strftime('%Y-%m-%d %H:%M:%S')
      end
      before do
        @account.reload
      end

      it 'should add software usage data' do
        name = "LAPTOP-#{Faker::Name.name}" + Time.now.strftime('%s')
        scan_agent_for_computer = create_scan_agent_and_hardware_ci(nil, {name: name, ci_type_id: @account.ci_types.laptop.id})
        @request.headers['AccessKey'] = scan_agent_for_computer.access_key
        app = add_software_to_computer(scan_agent_for_computer.config_item_id)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [@first_day, @second_day, @third_day]}]}
        expect(response).to be_successful
        app_inst = find_installation_by_name(app.name, scan_agent_for_computer.config_item_id)
        expect(app_inst.usage_data).not_to eq '0'.to_i
      end

      it 'should not update an invalid date' do
        name = "LAPTOP-#{Faker::Name.name}" + Time.now.strftime('%s')
        scan_agent_for_computer = create_scan_agent_and_hardware_ci(nil, {name: name, ci_type_id: @account.ci_types.laptop.id})
        @request.headers['AccessKey'] = scan_agent_for_computer.access_key
        app = add_software_to_computer(scan_agent_for_computer.config_item_id)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': ['39-04-90 09:34:25', @second_day, @third_day]}]}
        app_inst = find_installation_by_name(app.name, scan_agent_for_computer.config_item_id)
        expect(app_inst.first_used).to eq DateTime.strptime(@second_day, '%Y-%m-%d %H:%M:%S')
        expect(app_inst.last_used).to eq DateTime.strptime(@third_day, '%Y-%m-%d %H:%M:%S')
      end

      it 'should not update when last_used_dates array is nil' do
        name = "LAPTOP-#{Faker::Name.name}" + Time.now.strftime('%s')
        scan_agent_for_computer = create_scan_agent_and_hardware_ci(nil, {name: name, ci_type_id: @account.ci_types.laptop.id})
        @request.headers['AccessKey'] = scan_agent_for_computer.access_key
        app = add_software_to_computer(scan_agent_for_computer.config_item_id)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [@first_day, @second_day, @third_day]}]}
        expect(response).to be_successful
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': nil}]}
        app_inst = find_installation_by_name(app.name, scan_agent_for_computer.config_item_id)
        expect(app_inst.first_used).to eq DateTime.strptime(@first_day, '%Y-%m-%d %H:%M:%S')
        expect(app_inst.last_used).to eq DateTime.strptime(@third_day, '%Y-%m-%d %H:%M:%S')
      end

      it 'should not update when config_item_id is invalid' do
        name = "LAPTOP-#{Faker::Name.name}" + Time.now.strftime('%s')
        scan_agent_for_computer = create_scan_agent_and_hardware_ci(nil, {name: name, ci_type_id: @account.ci_types.laptop.id})
        @request.headers['AccessKey'] = scan_agent_for_computer.access_key
        ci_id = scan_agent_for_computer.config_item_id
        app = add_software_to_computer(ci_id)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [@first_day, @second_day, @third_day]}]}
        expect(response).to be_successful
        app_inst = find_installation_by_name(app.name, ci_id)
        usage_data_before_update = app_inst.usage_data
        scan_agent_for_computer.update(config_item_id: '0'.to_i)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [(DateTime.now.utc - 16.days).strftime('%Y-%m-%d %H:%M:%S')]}]}
        expect(app_inst.reload.usage_data).to eq usage_data_before_update.to_i
        scan_agent_for_computer.destroy
      end

      it 'should update software usage data' do
        name = "LAPTOP-#{Faker::Name.name}" + Time.now.strftime('%s')
        scan_agent_for_computer = create_scan_agent_and_hardware_ci(nil, {name: name, ci_type_id: @account.ci_types.laptop.id})
        @request.headers['AccessKey'] = scan_agent_for_computer.access_key
        app = add_software_to_computer(scan_agent_for_computer.config_item_id)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [@first_day, @second_day, @third_day]}]}
        expect(response).to be_successful
        app_inst = find_installation_by_name(app.name, scan_agent_for_computer.config_item_id)
        usage_data_before_update = app_inst.usage_data
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [(DateTime.now.utc - 16.days).strftime('%Y-%m-%d %H:%M:%S')]}]}
        expect(response).to be_successful
        expect(app_inst.reload.usage_data).not_to eq usage_data_before_update.to_i
      end

      it 'should not update usage data when bulk update fails' do
        name = "LAPTOP-#{Faker::Name.name}" + Time.now.strftime('%s')
        scan_agent_for_computer = create_scan_agent_and_hardware_ci(nil, {name: name, ci_type_id: @account.ci_types.laptop.id})
        @request.headers['AccessKey'] = scan_agent_for_computer.access_key
        app = add_software_to_computer(scan_agent_for_computer.config_item_id)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [@first_day, @second_day, @third_day]}]}
        expect(response).to be_successful
        app_inst = find_installation_by_name(app.name, scan_agent_for_computer.config_item_id)
        usage_data_before_update = app_inst.usage_data
        allow_any_instance_of(Cmdb::SoftwareUsageService).to receive(:bulk_insert).and_raise(StandardError)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [(DateTime.now.utc - 16.days).strftime('%Y-%m-%d %H:%M:%S')]}]}
        expect(app_inst.reload.usage_data).to eq usage_data_before_update.to_i
      end

      it 'should not update usage_data when existing usage data update fails' do
        name = "LAPTOP-#{Faker::Name.name}" + Time.now.strftime('%s')
        scan_agent_for_computer = create_scan_agent_and_hardware_ci(nil, {name: name, ci_type_id: @account.ci_types.laptop.id})
        @request.headers['AccessKey'] = scan_agent_for_computer.access_key
        app = add_software_to_computer(scan_agent_for_computer.config_item_id)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [@first_day, @second_day, @third_day]}]}
        expect(response).to be_successful
        app_inst = find_installation_by_name(app.name, scan_agent_for_computer.config_item_id)
        usage_data_before_update = app_inst.usage_data
        allow_any_instance_of(Cmdb::Application).to receive(:update_installations_usage).and_raise(StandardError)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [(DateTime.now.utc - 16.days).strftime('%Y-%m-%d %H:%M:%S')]}]}
        expect(app_inst.reload.usage_data).to eq usage_data_before_update.to_i
      end

      it 'should not update usage data for deleted assets' do
        name = "LAPTOP-#{Faker::Name.name}" + Time.now.strftime('%s')
        scan_agent_for_computer = create_scan_agent_and_hardware_ci(nil, {name: name, ci_type_id: @account.ci_types.laptop.id})
        @request.headers['AccessKey'] = scan_agent_for_computer.access_key
        app = add_software_to_computer(scan_agent_for_computer.config_item_id)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [@first_day, @second_day, @third_day]}]}
        expect(response).to be_successful
        app_inst = find_installation_by_name(app.name, scan_agent_for_computer.config_item_id)
        usage_data_before_update = app_inst.usage_data
        asset = Cmdb::ConfigItem.find_by(name: name)
        asset.update(deleted: true)
        post :add_usage_data, params: {'software_usage': [{'Name': app.name, 'LastUsedDates': [(DateTime.now.utc - 16.days).strftime('%Y-%m-%d %H:%M:%S')]}]}
        expect(app_inst.reload.usage_data).to eq usage_data_before_update.to_i
      end
    end
  end
end
