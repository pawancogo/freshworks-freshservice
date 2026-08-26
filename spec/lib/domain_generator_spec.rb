# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DomainGenerator, type: :helper do

  let(:sample_domain) { "test.#{DomainGenerator::HELPDESK_BASE_DOMAIN}" }

  before do
    allow(BaseRedis).to receive(:key_exists?).and_call_original
  end

  describe '.valid_domain?' do
    let(:sample_account) { instance_double(Account) }
    let(:domain_mapping) { instance_double(DomainMapping) }
    let(:validator) { instance_double(ActiveModel::Validations::PresenceValidator) }
    let(:errors) { double('errors') }

    before do
      allow(Account).to receive(:new).and_return(sample_account)
      allow(sample_account).to receive(:full_domain=)
      allow(sample_account).to receive(:domain)
      allow(sample_account).to receive(:full_domain).and_return(sample_domain)
      allow(sample_account).to receive(:errors).and_return(errors)
      allow(errors).to receive(:present?).and_return(false)
      allow(errors).to receive(:add)
      allow(errors).to receive(:[]).with(:domain).and_return([])
      allow(Account).to receive(:validators_on).with(:domain).and_return([validator])
      allow(validator).to receive(:validate_each)
    end

    context 'when local signup is disabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
        allow(DomainMapping).to receive(:new).with(domain: sample_domain).and_return(domain_mapping)
        allow(domain_mapping).to receive(:valid?).and_return(true)
        allow(described_class).to receive(:non_global_and_not_local_signup_enabled?).and_return(true)
        allow(described_class).to receive(:non_global_pod_domain_verification?).with(sample_domain).and_return(true)
      end

      it 'uses DomainMapping validation' do
        expect(described_class.valid_domain?(sample_domain)).to be true
      end

      it 'calls non_global_pod_domain_verification?' do
        expect(described_class).to receive(:non_global_pod_domain_verification?).with(sample_domain)
        described_class.valid_domain?(sample_domain)
      end

      it 'does not call non_global_pod_domain_verification? if invalid' do
        allow(domain_mapping).to receive(:valid?).and_return(false)
        expect(described_class).not_to receive(:non_global_pod_domain_verification?).with(sample_domain)
        described_class.valid_domain?(sample_domain)
      end
    end

    context 'when local signup is enabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
        allow(DomainMapping).to receive(:dm_exists_in_redis?).with(sample_domain).and_return(false)
        allow(described_class).to receive(:create_and_verify_cloudflare_entry).with(sample_domain, false).and_return(true)
      end

      it 'checks redis and creates cloudflare entry' do
        expect(described_class.valid_domain?(sample_domain)).to be true
      end
    end
  end

  describe '.valid_domain_for_change_url?' do
    let(:domain_mapping) { instance_double(DomainMapping) }

    context 'when local signup is disabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
        allow(DomainMapping).to receive(:new).with(domain: sample_domain).and_return(domain_mapping)
        allow(domain_mapping).to receive(:valid?).and_return(true)
        allow(described_class).to receive(:non_global_and_not_local_signup_enabled?).and_return(true)
        allow(described_class).to receive(:non_global_pod_domain_verification?).with(sample_domain).and_return(true)
      end

      it 'uses DomainMapping validation' do
        expect(described_class.valid_domain_for_change_url?(sample_domain)).to be true
      end

      it 'calls non_global_pod_domain_verification?' do
        expect(described_class).to receive(:non_global_pod_domain_verification?).with(sample_domain)
        described_class.valid_domain_for_change_url?(sample_domain)
      end

      it 'does not call non_global_pod_domain_verification? if invalid' do
        allow(domain_mapping).to receive(:valid?).and_return(false)
        expect(described_class).not_to receive(:non_global_pod_domain_verification?).with(sample_domain)
        described_class.valid_domain_for_change_url?(sample_domain)
      end
    end

    context 'when local signup is enabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
        allow(DomainMapping).to receive(:dm_exists_in_redis?).with(sample_domain).and_return(false)
        allow(described_class).to receive(:create_and_verify_cloudflare_entry).with(sample_domain, true).and_return(true)
      end

      it 'checks redis and creates cloudflare entry' do
        expect(described_class.valid_domain_for_change_url?(sample_domain)).to be true
      end
    end
  end

  describe '.unique_domain?' do
    let(:domain_mapping) { instance_double(DomainMapping) }

    context 'when local signup is disabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
        allow(DomainMapping).to receive(:new).with(domain: sample_domain).and_return(domain_mapping)
        allow(domain_mapping).to receive(:valid?).and_return(true)
      end

      it 'uses DomainMapping validation' do
        expect(described_class.unique_domain?(sample_domain)).to be true
      end
    end

    context 'when local signup is enabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
        allow(DomainMapping).to receive(:dm_exists_in_redis?).with(sample_domain).and_return(false)
        allow(described_class).to receive(:create_and_verify_cloudflare_entry).with(sample_domain, false).and_return(true)
      end

      it 'checks redis and creates cloudflare entry' do
        expect(described_class.unique_domain?(sample_domain)).to be true
      end
    end
  end

  describe '.create_and_verify_cloudflare_entry' do
    let(:pod_dns_update) { instance_double(PodDnsUpdate) }

    context 'when local signup is enabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
        allow(PodDnsUpdate).to receive(:new).and_return(pod_dns_update)
        allow(RequestStore).to receive(:store).and_return({})
      end

      it 'creates cloudflare entry' do
        allow(pod_dns_update).to receive(:safe_send).with(:create_cloudflare_record, sample_domain).and_return(nil)
        expect(described_class.create_and_verify_cloudflare_entry(sample_domain)).to be true
        expect(RequestStore.store[:clouflare_record_created]).to be true
      end

      it 'return true if custom domain' do
        expect(described_class.create_and_verify_cloudflare_entry('test.example.com')).to be true
      end

      context 'when CloudflareError occurs' do
        context 'when error code 81053 is present' do
          let(:error_response) do
            {
              'errors' => [
                { 'code' => 81053, 'message' => 'Domain already exists' }
              ]
            }
          end

          before do
            allow(pod_dns_update).to receive(:safe_send).with(:create_cloudflare_record, sample_domain)
              .and_raise(PodDnsUpdate::CloudflareError.new('Failed to create Cloudflare record', double(parsed_response: error_response)))
          end

          it 'returns false when error code 81053 is present' do
            expect(described_class.create_and_verify_cloudflare_entry(sample_domain)).to be false
          end

          it 'returns false when change_url is true' do
            expect(described_class.create_and_verify_cloudflare_entry(sample_domain, true)).to be false
          end

          it 'returns true for other error codes' do
            allow(pod_dns_update).to receive(:safe_send).with(:create_cloudflare_record, sample_domain)
              .and_raise(PodDnsUpdate::CloudflareError.new('Other error', double(parsed_response: { 'errors' => [{ 'code' => 12345 }] })))
            expect(described_class.create_and_verify_cloudflare_entry(sample_domain)).to be true
          end

          it 'returns true when errors array is empty' do
            allow(pod_dns_update).to receive(:safe_send).with(:create_cloudflare_record, sample_domain)
              .and_raise(PodDnsUpdate::CloudflareError.new('Other error', double(parsed_response: { 'errors' => [] })))
            expect(described_class.create_and_verify_cloudflare_entry(sample_domain)).to be true
          end

          it 'returns true when errors key is nil' do
            allow(pod_dns_update).to receive(:safe_send).with(:create_cloudflare_record, sample_domain)
              .and_raise(PodDnsUpdate::CloudflareError.new('Other error', double(parsed_response: { 'errors' => nil })))
            expect(described_class.create_and_verify_cloudflare_entry(sample_domain)).to be true
          end

          it 'logs and returns false when error code 81053 is present (line 74 else branch)' do
            allow(pod_dns_update).to receive(:safe_send).with(:create_cloudflare_record, sample_domain)
              .and_raise(PodDnsUpdate::CloudflareError.new('Record exists', double(parsed_response: { 'errors' => [{ 'code' => 81053 }] })))
            expect(Rails.logger).to receive(:info).with(/Record already exists for domain/)
            expect(described_class.create_and_verify_cloudflare_entry(sample_domain)).to be false
          end
        end
      end
    end
  end

  describe '.valid_portal_url?' do
    let(:portal_url) { "portal.#{DomainGenerator::HELPDESK_BASE_DOMAIN}" }

    it 'returns false when portal_url is blank (line 93)' do
      expect(described_class.valid_portal_url?('')).to be false
      expect(described_class.valid_portal_url?(nil)).to be false
    end

    context 'when exclude_portal_id is present (line 96-97)' do
      before do
        portal_relation = double('relation')
        allow(Portal).to receive(:where).with(portal_url: portal_url).and_return(portal_relation)
        allow(portal_relation).to receive(:where).and_return(portal_relation)
        allow(portal_relation).to receive(:not).with(id: 99).and_return(portal_relation)
        allow(portal_relation).to receive(:exists?).and_return(false)
        allow(described_class).to receive(:unique_domain?).with(portal_url).and_return(true)
        allow(described_class).to receive(:non_global_and_not_local_signup_enabled?).and_return(false)
      end

      it 'checks Portal table excluding the given portal id' do
        expect(described_class.valid_portal_url?(portal_url, exclude_portal_id: 99)).to be true
      end
    end

    context 'when exclude_portal_id is nil (line 96, 99)' do
      before do
        portal_relation = double('relation')
        allow(Portal).to receive(:where).with(portal_url: portal_url).and_return(portal_relation)
        allow(portal_relation).to receive(:exists?).and_return(false)
        allow(described_class).to receive(:unique_domain?).with(portal_url).and_return(true)
        allow(described_class).to receive(:non_global_and_not_local_signup_enabled?).and_return(false)
      end

      it 'checks Portal table without excluding any id' do
        expect(described_class.valid_portal_url?(portal_url)).to be true
      end
    end

    it 'returns false when portal already exists (line 101 then branch)' do
      portal_relation = double('relation')
      allow(Portal).to receive(:where).with(portal_url: portal_url).and_return(portal_relation)
      allow(portal_relation).to receive(:exists?).and_return(true)
      expect(described_class.valid_portal_url?(portal_url)).to be false
    end

    context 'when unique_domain? is true and non_global_and_not_local_signup_enabled? is true (line 105)' do
      before do
        portal_relation = double('relation')
        allow(Portal).to receive(:where).with(portal_url: portal_url).and_return(portal_relation)
        allow(portal_relation).to receive(:exists?).and_return(false)
        allow(described_class).to receive(:unique_domain?).with(portal_url).and_return(true)
        allow(described_class).to receive(:non_global_and_not_local_signup_enabled?).and_return(true)
        allow(described_class).to receive(:non_global_pod_domain_verification?).with(portal_url).and_return(true)
      end

      it 'returns result of non_global_pod_domain_verification?' do
        expect(described_class.valid_portal_url?(portal_url)).to be true
      end
    end

    context 'when unique_domain? is true and non_global_and_not_local_signup_enabled? is false (line 106)' do
      before do
        portal_relation = double('relation')
        allow(Portal).to receive(:where).with(portal_url: portal_url).and_return(portal_relation)
        allow(portal_relation).to receive(:exists?).and_return(false)
        allow(described_class).to receive(:unique_domain?).with(portal_url).and_return(true)
        allow(described_class).to receive(:non_global_and_not_local_signup_enabled?).and_return(false)
      end

      it 'returns valid (unique_domain? result)' do
        expect(described_class.valid_portal_url?(portal_url)).to be true
      end
    end

    it 'returns false when unique_domain? is false (line 106)' do
      portal_relation = double('relation')
      allow(Portal).to receive(:where).with(portal_url: portal_url).and_return(portal_relation)
      allow(portal_relation).to receive(:exists?).and_return(false)
      allow(described_class).to receive(:unique_domain?).with(portal_url).and_return(false)
      expect(described_class.valid_portal_url?(portal_url)).to be false
    end
  end

  describe '.valid_custom_domain?' do
    let(:domain_mapping) { instance_double(DomainMapping) }

    context 'when local signup is disabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
        allow(DomainMapping).to receive(:new).with(domain: 'test.example.com').and_return(domain_mapping)
        allow(domain_mapping).to receive(:valid?).and_return(true)
        allow(described_class).to receive(:non_global_and_not_local_signup_enabled?).and_return(true)
        allow(described_class).to receive(:non_global_pod_domain_verification?).with('test.example.com').and_return(true)
      end

      it 'uses DomainMapping validation' do
        expect(described_class.valid_custom_domain?('test.example.com')).to be true
      end

      it 'calls non_global_pod_domain_verification? if valid' do
        expect(described_class).to receive(:non_global_pod_domain_verification?).with('test.example.com')
        described_class.valid_custom_domain?('test.example.com')
      end

      it 'does not call non_global_pod_domain_verification? if invalid' do
        allow(domain_mapping).to receive(:valid?).and_return(false)
        expect(described_class).not_to receive(:non_global_pod_domain_verification?).with('test.example.com')
        described_class.valid_custom_domain?('test.example.com')
      end
    end

    context 'when local signup is enabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
        allow(DomainMapping).to receive(:dm_exists_in_redis?).with('test.example.com').and_return(false)
        allow(described_class).to receive(:create_and_verify_cloudflare_entry).with('test.example.com', false).and_return(true)
      end

      it 'checks redis and creates cloudflare entry' do
        expect(described_class.valid_custom_domain?('test.example.com')).to be true
      end
    end
  end

  describe '.non_global_and_not_local_signup_enabled?' do
    context 'when local signup is disabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
      end

      it 'returns true for non-global pods' do
        expect(described_class.non_global_and_not_local_signup_enabled?).to be true
      end
    end

    context 'when local signup is enabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
      end

      it 'returns false regardless of pod type' do
        expect(described_class.non_global_and_not_local_signup_enabled?).to be false
      end
    end
  end

  describe '.domain' do
    let(:params) do
      {
        user_email: 'test@example.com',
        account_name: 'Test Company'
      }
    end

    let(:domain_response) do
      {
        'account_id' => {
          'domain' => 'test-company.freshservice.com'
        }
      }
    end

    context 'when local signup is disabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
      end

      it 'calls connect_main_pod if non_global_pods' do
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
        allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return(domain_response)
        expect(Fdadmin::ApiCalls).to receive(:connect_main_pod)
        expect(described_class.new(params).domain).to eq('test-company.freshservice.com')
      end

      it 'does not call connect_main_pod if non_global_pods is false' do
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
        expect(Fdadmin::ApiCalls).not_to receive(:connect_main_pod)
        described_class.new(params).domain
      end
    end

    context 'when local signup is enabled' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
      end

      it 'calls generate_helpdesk_url if non_global_pods' do
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
        allow(described_class).to receive(:generate_helpdesk_url).and_return(domain_response)
        expect(described_class).to receive(:generate_helpdesk_url)
        described_class.new(params).domain
      end

      it 'call generate_helpdesk_url if non_global_pods is false' do
        allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
        allow(described_class).to receive(:generate_helpdesk_url).and_return(domain_response)
        expect(described_class).to receive(:generate_helpdesk_url)
        described_class.new(params).domain
      end
    end
  end

  describe 'Validations' do
    let(:base_params) do
      {
        user_email: 'test@example.com',
        account_name: 'Test Company'
      }
    end

    describe '#account_domain_validity' do
      let(:full_domain) { "custom-domain.#{DomainGenerator::HELPDESK_BASE_DOMAIN}" }

      context 'when account_domain is blank' do
        it 'does not validate when account_domain is nil' do
          params = base_params.merge(account_domain: nil)
          generator = described_class.new(params)
          expect(generator.valid?).to be true
        end

        it 'does not validate when account_domain is empty string' do
          params = base_params.merge(account_domain: '')
          generator = described_class.new(params)
          expect(generator.valid?).to be true
        end
      end

      context 'when local signup is disabled' do
        before do
          allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(false)
        end

        it 'does not validate account_domain even when present' do
          params = base_params.merge(account_domain: 'custom-domain')
          generator = described_class.new(params)
          expect(generator.valid?).to be true
          expect(generator.errors[:base]).to be_empty
        end
      end

      context 'when local signup is enabled and account_domain is present' do
        before do
          allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(true)
        end

        it 'is valid when domain is available' do
          params = base_params.merge(account_domain: 'custom-domain')
          allow(described_class).to receive(:valid_domain?).with(full_domain).and_return(true)

          generator = described_class.new(params)
          expect(generator.valid?).to be true
        end

        it 'is invalid when domain is not available' do
          params = base_params.merge(account_domain: 'custom-domain')
          allow(described_class).to receive(:valid_domain?).with(full_domain).and_return(false)

          generator = described_class.new(params)
          expect(generator.valid?).to be false
          expect(generator.errors[:base]).to include('domain is not available')
        end

        it 'handles domain with uppercase letters' do
          params = base_params.merge(account_domain: 'Custom-Domain')
          expected_domain = "custom-domain.#{DomainGenerator::HELPDESK_BASE_DOMAIN}"
          allow(described_class).to receive(:valid_domain?).with(expected_domain).and_return(true)

          generator = described_class.new(params)
          expect(generator.valid?).to be true
        end
      end
    end
  end
end
