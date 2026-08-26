# frozen_string_literal: true

require 'spec_helper'

RSpec.describe PodDnsUpdate do
  setup :activate_authlogic
  include WorkspaceHelper

  CF_CONFIG = YAML.load_file(Rails.root.join('config/cloudflare.yml')).symbolize_keys

  it { is_expected.to be_processed_in :fs_bot }

  before(:each) do
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow(CloudAdapter::Dns).to receive(:get_dns_zone_id)
      .and_return('Z30ZADC1NPKUJC')
  end

  describe '#perform' do
    context 'when target_method is :delete_cf_record' do
      it 'calls delete_cloudflare_record with domain name' do
        domain_name = 'test.com'
        expect_any_instance_of(PodDnsUpdate).to receive(:delete_cloudflare_record).with(domain_name)
        PodDnsUpdate.new.perform(domain_name: domain_name, target_method: :delete_cf_record)
      end
    end

    context 'when target_method is nil' do
      it 'calls map_cname_to_domain with domain config' do
        domain_config = { domain_name: 'test.com', region: 'us-east-1' }
        expect_any_instance_of(PodDnsUpdate).to receive(:map_cname_to_domain).with(domain_config)
        PodDnsUpdate.new.perform(domain_config)
      end
    end

    context 'when target_method is something else' do
      it 'calls remove_from_global_pod with request parameters' do
        request_params = { domain_name: 'test.com', target_method: :some_method }
        expect_any_instance_of(PodDnsUpdate).to receive(:remove_from_global_pod).with(request_params)
        PodDnsUpdate.new.perform(request_params)
      end
    end
  end

  describe 'execute Pod dns' do

    it 'should handle DNS delete and should not raise an exception for "DELETE"' do
      config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'DELETE'}
      allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).with(
        PodConfig['GLOBAL_REGION'],
        {
          hosted_zone_id: 'Z30ZADC1NPKUJC',
          change_batch: {
            changes: [
              {
                action: 'DELETE',
                resource_record_set: {
                  name: 'localhost.freshgenie.com',
                  type: 'CNAME',
                  ttl: 300,
                  resource_records: [{ value: 'cnametest.freshbase.co' }]
                }
              }
            ]
          }
        }
      ).and_raise(CloudWrapper::Dns::InvalidChangeBatch)
      expect(CloudAdapter::Dns).to receive(:change_resource_record_sets).at_least(2).times
      PodDnsUpdate.new.perform(config)
    end

    it 'should handle DNS update and raise an exception for "UPSERT"' do
      allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once
      .and_raise(CloudWrapper::Dns::InvalidChangeBatch)
      expect { PodDnsUpdate.new.perform({domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'UPSERT'}) }.to raise_error(CloudWrapper::Dns::InvalidChangeBatch)
    end

    describe 'execute Pod dns update for cloudflare' do

      it 'should delete pod dns and create a new entry for the domain' do
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).with(
          PodConfig['GLOBAL_REGION'],
          {
            change_batch:            {changes:              [{action: 'CREATE',
                resource_record_set:                 {name: 'localhost.freshgenie.com',
                  resource_records: [{value: 'cnametest.freshbase.co'}],
                  ttl: 300,
                  type: 'CNAME'}},
                {action: 'DELETE',
                resource_record_set:                 {name: 'localhost.freshgenie.com',
                resource_records: [{value: 'cnametest.freshbase.co'}],
                ttl: 300,
                type: 'CNAME'}}]},
          hosted_zone_id: 'Z30ZADC1NPKUJC'})
        domain_config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'UPDATE', old_domain:@account.full_domain}
        PodDnsUpdate.new.perform(domain_config)
      end
    end

    context 'cloudflare' do
      it 'should not call cloudflare record creation when redis flag is not enabled' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(false)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'UPSERT'}
        expect(PodDnsUpdate).not_to receive(:handle_cloudflare_record)
        PodDnsUpdate.new.perform(config)
      end

      it 'should create cloudflare record when redis flag is enabled' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records").
        with(
          body: "{\"content\":\"#{CF_CONFIG[:record_value]}\",\"name\":\"#{@account.full_domain}\",\"proxied\":true,\"type\":\"CNAME\",\"ttl\":60}",
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: '', headers: {})
        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'UPSERT'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.not_to raise_error('Cloudflare Creation error')
      end

      it 'should skip cloudflare record creation when skip_cf_create is true' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        config = {
          domain_name: @account.full_domain,
          region: PodConfig['CURRENT_POD'],
          action: 'UPSERT',
          skip_cf_create: true
        }

        expect_any_instance_of(PodDnsUpdate).not_to receive(:create_cloudflare_record)
        PodDnsUpdate.new.perform(config)
      end

      it 'should skip cloudflare record creation in update action when skip_cf_create is true' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        config = {
          domain_name: @account.full_domain,
          old_domain: 'old.freshgenie.com',
          region: PodConfig['CURRENT_POD'],
          action: 'UPDATE',
          skip_cf_create: true
        }

        expect_any_instance_of(PodDnsUpdate).not_to receive(:create_cloudflare_record)
        expect_any_instance_of(PodDnsUpdate).to receive(:delete_cloudflare_record).with('old.freshgenie.com')
        PodDnsUpdate.new.perform(config)
      end

      it 'should raise error when cloudflare record creation responds with non 200' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records").
        with(
          body: "{\"content\":\"#{CF_CONFIG[:record_value]}\",\"name\":\"#{@account.full_domain}\",\"proxied\":true,\"type\":\"CNAME\",\"ttl\":60}",
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 400, body: '', headers: {})
        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'UPSERT'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.to raise_error('Cloudflare Creation error')
      end

      it 'should raise error when cloudflare record creation raises error' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records").
        with(
          body: "{\"content\":\"#{CF_CONFIG[:record_value]}\",\"name\":\"#{@account.full_domain}\",\"proxied\":true,\"type\":\"CNAME\",\"ttl\":60}",
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_raise(StandardError)
        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'UPSERT'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.to raise_error(PodDnsUpdate::CloudflareError)
      end

      it 'should create regional hostname while creating new record in EUC' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records").
        with(
          body: "{\"content\":\"#{CF_CONFIG[:record_value]}\",\"name\":\"#{@account.full_domain}\",\"proxied\":true,\"type\":\"CNAME\",\"ttl\":60}",
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: '', headers: {})
        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/addressing/regional_hostnames").
        with(
          body: "{'region_key':'eu', 'hostname': \"#{@account.full_domain}\"}",
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: '', headers: {})
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('eu-central-1')
        allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_call_original
        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'UPSERT'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.not_to raise_error('Cloudflare Creation error')
      end

      it 'should fail when create regional hostname responds non 200' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records").
        with(
          body: "{\"content\":\"#{CF_CONFIG[:record_value]}\",\"name\":\"#{@account.full_domain}\",\"proxied\":true,\"type\":\"CNAME\",\"ttl\":60}",
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: '', headers: {})
        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/addressing/regional_hostnames").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 400, body: '', headers: {})
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('eu-central-1')
        allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_call_original
        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'UPSERT'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.to raise_error('Cloudflare Creation error')
      end

      it 'should fail when create regional hostname raises error' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records").
        with(
          body: "{\"content\":\"#{CF_CONFIG[:record_value]}\",\"name\":\"#{@account.full_domain}\",\"proxied\":true,\"type\":\"CNAME\",\"ttl\":60}",
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: '', headers: {})
        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/addressing/regional_hostnames").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_raise(StandardError)
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('eu-central-1')
        allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_call_original
        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'UPSERT'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.to raise_error(StandardError)
      end

      it 'should delete cloudflare record' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=#{@account.full_domain}&type=CNAME").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: JSON.generate({success: true, result:[{id: 'testing'}]}), headers: {'Content-Type' => 'application/json'})
        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records/testing").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: '', headers: {})

        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'DELETE'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.not_to raise_error('Cloudflare Creation error')
      end

      it 'delete cloudflare record should raise error for non 2xx' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=#{@account.full_domain}&type=CNAME").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: JSON.generate({success: true, result:[{id: 'testing'}]}), headers: {'Content-Type' => 'application/json'})
        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records/testing").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 400, body: '', headers: {})

        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'DELETE'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.to raise_error('Cloudflare Creation error')
      end

      it 'delete cloudflare record should raise error when api call is raising error' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        allow_any_instance_of(PodDnsUpdate).to receive(:fetch_cloudflare_record).and_raise(StandardError)

        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'DELETE'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.not_to raise_error('Cloudflare Creation error')
      end

      it 'should not call delete, when fetch is non 2xx' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=#{@account.full_domain}&type=CNAME").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 400, body: '', headers: {})

        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'DELETE'}
        expect_any_instance_of(PodDnsUpdate).to receive(:make_api_request_to_cloudflare).once.and_call_original
        PodDnsUpdate.new.perform(config)
      end

      it 'should not call delete, when fetch record success is false' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=#{@account.full_domain}&type=CNAME").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: JSON.generate({success: false, result:[{id: 'testing'}]}), headers: {'Content-Type' => 'application/json'})

        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'DELETE'}
        expect_any_instance_of(PodDnsUpdate).to receive(:make_api_request_to_cloudflare).once.and_call_original
        PodDnsUpdate.new.perform(config)
      end

      it 'returns record id when fetch_cloudflare_record response is successful with result present' do
        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=#{@account.full_domain}&type=CNAME").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: JSON.generate({success: true, result:[{id: 'testing'}]}), headers: {'Content-Type' => 'application/json'})

        record_id = PodDnsUpdate.new.send(:fetch_cloudflare_record, @account.full_domain)
        expect(record_id).to eq('testing')
      end

      it 'returns nil when fetch_cloudflare_record response is successful with empty result array' do
        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=#{@account.full_domain}&type=CNAME").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: JSON.generate({success: true, result:[]}), headers: {'Content-Type' => 'application/json'})

        record_id = PodDnsUpdate.new.send(:fetch_cloudflare_record, @account.full_domain)
        expect(record_id).to be_nil
      end

      it 'should not call delete, when fetch record raises error' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        allow_any_instance_of(PodDnsUpdate).to receive(:make_api_request_to_cloudflare).and_raise(StandardError)
        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'DELETE'}
        expect(Rails.logger).to receive(:info).with(/Error while fetching record from cloudflare/).and_call_original
        PodDnsUpdate.new.perform(config)
      end

      it 'should delete regional hostname record if region is EUC' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=#{@account.full_domain}&type=CNAME").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: JSON.generate({success: true, result:[{id: 'testing'}]}), headers: {'Content-Type' => 'application/json'})
        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records/testing").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: '', headers: {})

        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/addressing/regional_hostnames/#{@account.full_domain}").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: '', headers: {})

        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'DELETE'}
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('eu-central-1')
        allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_call_original
        expect do
          PodDnsUpdate.new.perform(config)
        end.not_to raise_error('Cloudflare Creation error')
      end

      it 'should error log when delete regional hostname record returns non 2xx' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=#{@account.full_domain}&type=CNAME").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: JSON.generate({success: true, result:[{id: 'testing'}]}), headers: {'Content-Type' => 'application/json'})
        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records/testing").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: '', headers: {})

        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/addressing/regional_hostnames/#{@account.full_domain}").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 400, body: '', headers: {})

        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'DELETE'}
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('eu-central-1')
        allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_call_original
        allow(PodConfig).to receive(:[]).with('GLOBAL_REGION').and_call_original
        expect(Rails.logger).to receive(:info).with(/Error in deleting regional hostname/).and_call_original
        PodDnsUpdate.new.perform(config)
      end

      it 'should error log when delete regional hostname record raises error' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=#{@account.full_domain}&type=CNAME").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: JSON.generate({success: true, result:[{id: 'testing'}]}), headers: {'Content-Type' => 'application/json'})
        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records/testing").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_return(status: 200, body: '', headers: {})

        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/addressing/regional_hostnames/#{@account.full_domain}").
        with(
          headers: {
          'Accept' => 'application/json',
          'Content-Type' => 'application/json',
          'X-Auth-Email' => CF_CONFIG[:email],
          'X-Auth-Key' => CF_CONFIG[:auth_key]
        }).to_raise(StandardError)

        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'DELETE'}
        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('eu-central-1')
        allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_call_original
        allow(PodConfig).to receive(:[]).with('GLOBAL_REGION').and_call_original
        expect(Rails.logger).to receive(:info).with(/Error while making request to Cloudflare/).and_call_original
        expect(Rails.logger).to receive(:info).with(/Error in deleting regional hostname/).and_call_original
        PodDnsUpdate.new.perform(config)
      end

      it 'should call create and delete for update' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})
        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=test.freshgenie.com&type=CNAME").
        to_return(status: 200, body: JSON.generate({success: true, result:[{id: 'testing'}]}), headers: {'Content-Type' => 'application/json'})
        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records/testing").
        to_return(status: 200, body: '', headers: {})

        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records").
        to_return(status: 200, body: '', headers: {})

        config = {domain_name: @account.full_domain, old_domain: 'test.freshgenie.com', region: PodConfig['CURRENT_POD'], action: 'UPDATE'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.not_to raise_error('Cloudflare Creation error')
      end

      it 'should call create and delete regional hostname for update when region is EUC' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})

        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records").
        to_return(status: 200, body: '', headers: {})
        stub_request(:post, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/addressing/regional_hostnames").
        to_return(status: 200, body: '', headers: {})

        stub_request(:get, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=test.freshgenie.com&type=CNAME").
        to_return(status: 200, body: JSON.generate({success: true, result:[{id: 'testing'}]}), headers: {'Content-Type' => 'application/json'})
        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records/testing").
        to_return(status: 200, body: '', headers: {})
        stub_request(:delete, "https://api.cloudflare.com/client/v4/zones/#{CF_CONFIG[:zone_id]}/addressing/regional_hostnames/#{@account.full_domain}").
        to_return(status: 200, body: '', headers: {})

        allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('eu-central-1')
        allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_call_original

        config = {domain_name: @account.full_domain, old_domain: 'test.freshgenie.com', region: PodConfig['CURRENT_POD'], action: 'UPDATE'}
        expect do
          PodDnsUpdate.new.perform(config)
        end.not_to raise_error('Cloudflare Creation error')
      end

      it 'should not call cloudflare methods when action is not valid' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})

        expect_any_instance_of(PodDnsUpdate).not_to receive(:make_api_request_to_cloudflare)
        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD'], action: 'INVALID'}
        PodDnsUpdate.new.perform(config)
      end

      it 'should not call cloudflare methods when action is not passed' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE).and_return(true)
        allow(CloudAdapter::Dns).to receive(:change_resource_record_sets).once.and_return({})

        expect_any_instance_of(PodDnsUpdate).not_to receive(:make_api_request_to_cloudflare)
        config = {domain_name: @account.full_domain, region: PodConfig['CURRENT_POD']}
        PodDnsUpdate.new.perform(config)
      end
    end
  end
end
