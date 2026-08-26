# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DomainMapping, type: :model do
  include FactoryBot::Syntax::Methods

  # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
  let(:domain_mapping) { build(:domain_mapping) }
  let(:shard) { create(:shard_mapping) }
  let(:helpdesk_host) { Helpdesk::HOST[Rails.env.to_sym] }
  let(:provisioned_host) { "sub-account.#{helpdesk_host}" }

  describe 'validations' do
    it 'validates uniqueness of domain' do
      create(:domain_mapping, domain: 'test.com')
      new_domain = build(:domain_mapping, domain: 'test.com')
      expect(new_domain).not_to be_valid
      expect(new_domain.errors[:domain]).to include('has already been taken')
    end
  end

  describe 'callbacks' do
    describe 'after_update' do
      it 'clears cache when domain changes' do
        domain_mapping.save!
        expect(domain_mapping).to receive(:clear_cache)
        domain_mapping.update(domain: 'new-domain.com')
      end

      it 'updates route53 when domain changes' do
        domain_mapping.save!
        expect(domain_mapping).to receive(:update_route53)
        domain_mapping.update(domain: 'new-domain.com')
      end
    end

    describe 'after_destroy' do
      it 'clears cache' do
        domain_mapping.save!
        expect(domain_mapping).to receive(:clear_cache)
        domain_mapping.destroy
      end

      it 'deletes route53' do
        domain_mapping.save!
        expect(domain_mapping).to receive(:delete_route_53)
        domain_mapping.destroy
      end
    end

    describe 'after_commit' do
      it 'clears cache on create' do
        expect_any_instance_of(DomainMapping).to receive(:clear_cache)
        create(:domain_mapping)
      end

      it 'creates route53 on create' do
        expect_any_instance_of(DomainMapping).to receive(:create_route_53)
        create(:domain_mapping)
      end

      it 'updates dm in redis unless non_global_call' do
        allow_any_instance_of(DomainMapping).to receive(:non_global_call?).and_return(false)
        expect_any_instance_of(DomainMapping).to receive(:update_dm_in_redis)
        create(:domain_mapping)
      end

      it 'deletes us cf record if global_and_not_cname' do
        allow_any_instance_of(DomainMapping).to receive(:global_and_not_cname?).and_return(true)
        expect_any_instance_of(DomainMapping).to receive(:delete_us_cf_record_later)
        create(:domain_mapping)
      end
    end
  end

  describe '#clear_cache' do
    it 'deletes domain from cache' do
      expect(MemcacheKeys).to receive(:delete_from_cache).with(domain_mapping.domain)
      domain_mapping.clear_cache
    end

    it 'clears global pod cache if non global pods' do
      allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      expect(domain_mapping).to receive(:clear_global_pod_cache)
      domain_mapping.clear_cache
    end
  end

  describe '#update_route53' do
    it 'updates route53 with old domain if non_global_and_not_cname' do
      allow(domain_mapping).to receive(:non_global_and_not_cname?).and_return(true)
      expect(domain_mapping).to receive(:update_route_53).with({action: 'UPDATE', old_domain: domain_mapping.domain_before_last_save})
      domain_mapping.update_route53
    end

    it 'enqueues DELETE for previous hostname when portal moves from provisioned *.HOST to custom domain' do
      allow(domain_mapping).to receive(:non_global_and_not_cname?).and_return(false)
      allow(domain_mapping).to receive(:non_global_and_updated_to_custom_domain?).and_return(true)
      allow(domain_mapping).to receive(:domain_before_last_save).and_return(provisioned_host)
      expect(domain_mapping).to receive(:update_route_53).with(
        hash_including(action: 'DELETE', domain_name: provisioned_host)
      )
      domain_mapping.update_route53
    end

    it 'does not enqueue when neither UPDATE nor custom-domain DELETE applies' do
      allow(domain_mapping).to receive(:non_global_and_not_cname?).and_return(false)
      allow(domain_mapping).to receive(:non_global_and_updated_to_custom_domain?).and_return(false)
      expect(domain_mapping).not_to receive(:update_route_53)
      domain_mapping.update_route53
    end

    it 'does not enqueue DELETE when non_global_and_not_cname? is true (UPDATE returns first)' do
      allow(domain_mapping).to receive(:non_global_and_not_cname?).and_return(true)
      allow(domain_mapping).to receive(:non_global_and_updated_to_custom_domain?).and_return(true)
      expect(domain_mapping).to receive(:update_route_53).once.with(
        {action: 'UPDATE', old_domain: domain_mapping.domain_before_last_save}
      )
      domain_mapping.update_route53
    end
  end

  describe '#create_route_53' do
    it 'updates route53 with UPSERT action if non_global_and_not_cname' do
      allow(domain_mapping).to receive(:non_global_and_not_cname?).and_return(true)
      expect(domain_mapping).to receive(:update_route_53).with({action: 'UPSERT'})
      domain_mapping.create_route_53
    end
  end

  describe '#delete_route_53' do
    it 'updates route53 with DELETE action if non_global_and_not_cname' do
      allow(domain_mapping).to receive(:non_global_and_not_cname?).and_return(true)
      expect(domain_mapping).to receive(:update_route_53).with({action: 'DELETE'})
      domain_mapping.delete_route_53
    end
  end

  describe '#update_route_53' do
    it 'enqueues PodDnsUpdate worker with correct config' do
      options = {action: 'UPDATE', old_domain: 'old.com'}
      expected_config = {
        domain_name: domain_mapping.domain,
        region: PodConfig['CURRENT_POD'],
        action: 'UPDATE',
        old_domain: 'old.com'
      }
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(PodDnsUpdate, expected_config)
      domain_mapping.update_route_53(options)
    end

    it 'skips cloudflare creation if already created' do
      RequestStore.store[:clouflare_record_created] = true
      options = {action: 'UPDATE'}
      expected_config = {
        domain_name: domain_mapping.domain,
        region: PodConfig['CURRENT_POD'],
        action: 'UPDATE',
        skip_cf_create: true
      }
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(PodDnsUpdate, expected_config)
      domain_mapping.update_route_53(options)
    end
  end

  describe '#delete_us_cf_record' do
    it 'enqueues PodDnsUpdate worker to delete cf record' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(Scheduler::KairosScheduler, anything)
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(PodDnsUpdate, anything)
      domain_mapping.delete_us_cf_record
    end
  end

  describe '#clear_global_pod_cache' do
    context 'when local signup is not enabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      end

      it 'connects to main pod' do
        request_parameters = {
          domain: [domain_mapping.domain],
          target_method: :clear_domain_mapping_cache_for_pods
        }
        expect(Fdadmin::ApiCalls).to receive(:connect_main_pod).with(request_parameters)
        domain_mapping.clear_global_pod_cache
      end
    end

    context 'when local signup is enabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
      end

      it 'enqueues PodShardMappingUpdate worker' do
        request_parameters = {
          domain: [domain_mapping.domain],
          target_method: :clear_domain_mapping_cache_for_pods
        }
        expect(GlobalSidekiqWorker).to receive(:enqueue).with(PodShardMappingUpdate, request_parameters)
        domain_mapping.clear_global_pod_cache
      end
    end
  end

  describe '.dm_exists_in_redis?' do
    it 'checks if domain exists in redis' do
      domain = 'test.com'
      app_domain = PodConfig['app_domain']
      expect(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::DOMAIN_MAPPINGS, domain)
      described_class.dm_exists_in_redis?("#{domain}.#{app_domain}")
    end
  end

  describe 'private methods' do
    describe '#global_and_not_cname?' do
      it 'returns true when conditions are met' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
        allow(domain_mapping).to receive(:portal_id).and_return(nil)
        allow(shard).to receive(:pod_info).and_return(PodConfig['GLOBAL_POD'])
        expect(domain_mapping.send(:global_and_not_cname?)).to be true
      end
    end

    describe '#non_global_and_not_cname?' do
      it 'returns true when conditions are met' do
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
        allow(domain_mapping).to receive(:portal_id).and_return(nil)
        allow(domain_mapping).to receive(:domain).and_return('anything.example.com')
        expect(domain_mapping.send(:non_global_and_not_cname?)).to be true
      end

      it 'returns true on non-global pods for portal URL mapping when domain is default subdomain under Helpdesk::HOST' do
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
        allow(domain_mapping).to receive(:portal_id).and_return(123)
        allow(domain_mapping).to receive(:domain).and_return("mysub-account.#{helpdesk_host}")
        expect(domain_mapping.send(:non_global_and_not_cname?)).to be true
      end

      it 'returns false on non-global pods for portal URL mapping with custom domain (not under Helpdesk::HOST)' do
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
        allow(domain_mapping).to receive(:portal_id).and_return(123)
        allow(domain_mapping).to receive(:domain).and_return('custom.example.com')
        expect(domain_mapping.send(:non_global_and_not_cname?)).to be false
      end

      it 'returns false on non-global pods for portal URL mapping when domain is blank' do
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
        allow(domain_mapping).to receive(:portal_id).and_return(123)
        allow(domain_mapping).to receive(:domain).and_return('')
        expect(domain_mapping.send(:non_global_and_not_cname?)).to be false
      end

      it 'returns false when not on non-global pods (e.g. global pod), regardless of portal_id and domain' do
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
        allow(domain_mapping).to receive(:portal_id).and_return(123)
        allow(domain_mapping).to receive(:domain).and_return("mysub-account.#{helpdesk_host}")
        expect(domain_mapping.send(:non_global_and_not_cname?)).to be false
      end
    end

    describe '#non_global_and_updated_to_custom_domain?' do
      let(:custom_portal_domain) { 'custom.example.com' }

      before do
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(non_global_pods)
        domain_mapping.portal_id = mapping_portal_id
        allow(domain_mapping).to receive(:domain_before_last_save).and_return(before_save_domain)
        allow(domain_mapping).to receive(:domain).and_return(custom_portal_domain)
      end

      let(:non_global_pods) { true }
      let(:mapping_portal_id) { 123 }
      let(:before_save_domain) { provisioned_host }

      it 'returns true when portal moves from provisioned Helpdesk::HOST to custom domain' do
        expect(domain_mapping.send(:non_global_and_updated_to_custom_domain?)).to be true
      end

      context 'when not on non-global pods' do
        let(:non_global_pods) { false }

        it { expect(domain_mapping.send(:non_global_and_updated_to_custom_domain?)).to be false }
      end

      context 'when portal_id is nil' do
        let(:mapping_portal_id) { nil }

        it { expect(domain_mapping.send(:non_global_and_updated_to_custom_domain?)).to be false }
      end

      context 'when previous domain was not under Helpdesk::HOST' do
        let(:before_save_domain) { 'other.example.com' }

        it { expect(domain_mapping.send(:non_global_and_updated_to_custom_domain?)).to be false }
      end

      context 'when domain_before_last_save is blank' do
        let(:before_save_domain) { nil }

        it { expect(domain_mapping.send(:non_global_and_updated_to_custom_domain?)).to be false }
      end
    end

    describe '#remove_fs_domain' do
      it 'removes app domain suffix' do
        app_domain = PodConfig['app_domain']
        domain = "test.#{app_domain}"
        expect(domain_mapping.send(:remove_fs_domain, domain)).to eq('test')
      end
    end

    describe '#non_global_call?' do
      it 'returns true when conditions are met' do
        allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('global')
        allow(PodConfig).to receive(:[]).with('GLOBAL_POD').and_return('global')
        allow(domain_mapping).to receive_message_chain(:shard, :pod_info).and_return('non_global')
        expect(domain_mapping.send(:non_global_call?)).to be true
      end
    end
  end

  # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
end
