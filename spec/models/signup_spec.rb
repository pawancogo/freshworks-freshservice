# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Signup, type: :model do
  let(:signup) { described_class.new }

  let(:account) do
    instance_double(Account,
      valid?: true,
      full_domain: 'test.freshservice.com',
      id: Faker::Number.number(digits: 4).to_i,
      errors: double(add: nil),
      sandbox_account?: false,
      cloned_account?: false)
  end

  describe '#signup_plan_name' do
    let(:signup) { described_class.new }

    before do
      # Ensure we don't short-circuit to :core (MSP mode)
      allow(signup).to receive(:account_mode).and_return(AccountConstants::ITSM_ACCOUNT_MODE)
    end

    context 'when cloud_type is ESM' do
      it 'returns :businessteampro' do
        signup.cloud_type_params = { 'name' => Subscription::CLOUD_TYPES[:esm] }
        expect(signup.send(:signup_plan_name)).to eq(:businessteampro)
      end
    end

    context 'when cloud_type is not ESM or missing' do
      it 'returns enterprise plan id' do
        signup.cloud_type_params = nil
        expect(signup.send(:signup_plan_name)).to eq(:enterprise)
      end
    end
  end

  let(:shard_mapping) do
    instance_double(ShardMapping,
      id: 1,
      domains: double(build: true)
    )
  end

  let(:global_pod_response) { { 'account_id' => 1 } }

  before do
    allow(signup).to receive(:account).and_return(account)
    allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(true)
    allow(BaseRedis).to receive(:key_exists?).and_return(false)
    allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('pod1')
    allow(PodConfig).to receive(:[]).with('CURRENT_REGION').and_return('us-east-1')
    allow(ShardMapping).to receive(:latest_shard).and_return('shard1')
    allow(ShardMapping).to receive(:acc_id_from_redis).and_return(1)
  end

  describe '#create_global_shard' do
    context 'when account is valid' do
      before do
        allow(account).to receive(:valid?).and_return(true)
      end

      context 'when local signup is disabled' do
        before do
          allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(false)
        end

        it 'connects to main pod and creates shard mapping' do
          expected_params = {
            domain: 'test.freshservice.com',
            target_method: :set_shard_mapping_for_pods,
            shard: {
              shard_name: 'shard1',
              status: 200,
              pod_info: 'pod1',
              region: 'us-east-1'
            }
          }

          expect(Fdadmin::ApiCalls).to receive(:connect_main_pod).with(expected_params)
                                                                 .and_return(global_pod_response)

          expect(ShardMapping).to receive(:new).and_return(shard_mapping)
          expect(shard_mapping).to receive(:id=).with(1)
          expect(shard_mapping).to receive(:save!)

          signup.send(:create_global_shard)
        end

        it 'adds error and aborts when main pod connection fails' do
          allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_raise(StandardError)
          expect(account.errors).to receive(:add).with(:Sorry, message: 'Unable to create your domain, Please contact support or try again later')
          expect { signup.send(:create_global_shard) }.to throw_symbol(:abort)
        end

        it 'adds error and aborts when account_id is not returned' do
          allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return({})
          expect(account.errors).to receive(:add).with(:Sorry, message: 'Domain is not available!')
          expect { signup.send(:create_global_shard) }.to throw_symbol(:abort)
        end

        it 'adds error and aborts when global_pod_response is nil' do
          allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return(nil)
          expect(account.errors).to receive(:add).with(:Sorry, message: 'Domain is not available!')
          expect { signup.send(:create_global_shard) }.to throw_symbol(:abort)
        end
      end

      context 'when local signup is enabled' do
        before do
          allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::LOCAL_SIGNUP_ENABLED).and_return(true)
          allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::ACCOUNT_ID_FROM_REDIS).and_return(true)
        end

        context 'when cloudflare record is not created' do
          before do
            allow(RequestStore.store).to receive(:[]).and_call_original
            allow(RequestStore.store).to receive(:[]).with(:clouflare_record_created).and_return(false)
          end

          it 'connects to main pod and creates shard mapping' do
            expected_params = {
              domain: 'test.freshservice.com',
              target_method: :set_shard_mapping_for_pods,
              shard: {
                shard_name: 'shard1',
                status: 200,
                pod_info: 'pod1',
                region: 'us-east-1',
                account_id: 1
              }
            }

            expect(Fdadmin::ApiCalls).to receive(:connect_main_pod).with(expected_params)
                                                                   .and_return(global_pod_response)

            expect(ShardMapping).to receive(:new).and_return(shard_mapping)
            expect(shard_mapping).to receive(:id=).with(1)
            expect(shard_mapping).to receive(:save_with_retry!)

            signup.send(:create_global_shard)
          end

          it 'adds error and aborts when global_pod_response is nil' do
            allow(Fdadmin::ApiCalls).to receive(:connect_main_pod).and_return(nil)
            expect(account.errors).to receive(:add).with(:Sorry, message: 'Domain is not available!')
            expect { signup.send(:create_global_shard) }.to throw_symbol(:abort)
          end
        end

        context 'when cloudflare record is created' do
          before do
            allow(RequestStore.store).to receive(:[]).and_call_original
            allow(RequestStore.store).to receive(:[]).with(:clouflare_record_created).and_return(true)
          end

          it 'creates local shard mapping and enqueues update job' do
            expect(ShardMapping).to receive(:new).and_return(shard_mapping)
            expect(shard_mapping).to receive(:id=).with(1)
            expect(shard_mapping).to receive(:save_with_retry!)

            expected_params = {
              domain: 'test.freshservice.com',
              target_method: :set_shard_mapping_for_pods,
              shard: {
                shard_name: 'shard1',
                status: 200,
                pod_info: 'pod1',
                region: 'us-east-1',
                account_id: 1
              }
            }

            expect(GlobalSidekiqWorker).to receive(:enqueue).with(PodShardMappingUpdate, expected_params)

            signup.send(:create_global_shard)
          end
        end
      end
    end

    context 'when account is invalid' do
      before do
        allow(account).to receive(:valid?).and_return(false)
      end

      it 'does not create shard mapping' do
        expect(Fdadmin::ApiCalls).not_to receive(:connect_main_pod)
        expect(ShardMapping).not_to receive(:new)
        signup.send(:create_global_shard)
      end
    end
  end

  describe '#seed_fixtures' do
    let(:signup) { described_class.new }

    before do
      allow(signup).to receive(:skip_seed_populate?).and_return(false)
      allow(Seeds::FixtureHandler).to receive(:seed)
    end

    it 'seeds common fixtures' do
      signup.send(:seed_fixtures)
      expect(Seeds::FixtureHandler).to have_received(:seed).with(:account, %w[system_user ticket_sla_policy ticket_fields ticket_statuses])
    end

    it 'seeds mode-specific fixtures' do
      signup.send(:seed_fixtures)
      expect(Seeds::FixtureHandler).to have_received(:seed).with(:account, %w[contact_fields map_global_fields priority_matrix])
    end

    it 'does not seed if skip_seed_populate? returns true' do
      allow(signup).to receive(:skip_seed_populate?).and_return(true)
      signup.send(:seed_fixtures)
      expect(Seeds::FixtureHandler).not_to have_received(:seed)
    end
  end

  describe '#enable_freshid_msp_signup' do
    let(:account) { instance_double('Account') }
    let(:signup) { described_class.new }

    before do
      allow(signup).to receive(:account).and_return(account)
    end

    it 'calls enable_freshid_phase3! if not sandbox, not clone, not detached clone' do
      allow(account).to receive(:sandbox_account?).and_return(false)
      allow(account).to receive(:detached_clone_account?).and_return(false)
      Thread.current[:account_clone] = nil
      expect(account).to receive(:enable_freshid_phase3!)
      signup.enable_freshid_msp_signup
    end

    it 'does not call enable_freshid_phase3! if sandbox_account?' do
      allow(account).to receive(:sandbox_account?).and_return(true)
      allow(account).to receive(:detached_clone_account?).and_return(false)
      Thread.current[:account_clone] = nil
      expect(account).not_to receive(:enable_freshid_phase3!)
      signup.enable_freshid_msp_signup
    end

    it 'does not call enable_freshid_phase3! if Thread.current[:account_clone] is true' do
      allow(account).to receive(:sandbox_account?).and_return(false)
      allow(account).to receive(:detached_clone_account?).and_return(false)
      Thread.current[:account_clone] = true
      expect(account).not_to receive(:enable_freshid_phase3!)
      signup.enable_freshid_msp_signup
      Thread.current[:account_clone] = nil
    end
  end

  describe '#build_account_additional_settings' do
    let(:account) { instance_double('Account') }
    let(:signup) { described_class.new }

    before do
      allow(signup).to receive(:account).and_return(account)
      allow(account).to receive(:sandbox_account?).and_return(false)
      allow(account).to receive(:cloned_account?).and_return(false)
      allow(account).to receive(:detached_clone_account?).and_return(true)
      allow(account).to receive(:copilot_license_key).and_return('test_license_key')
      allow(account).to receive(:freshid_v2_signup_allowed?).and_return(false)
      allow(account).to receive(:mode).and_return(nil)
      allow(account).to receive(:memoized_redis_keys).and_return(Hash.new(false))
      allow(account).to receive(:build_account_additional_settings)
      allow(account).to receive(:append_flags)
      allow(account).to receive(:instance_variable_set)
      allow(account).to receive(:mode).and_return('itsm')
    end

    it 'adds detached_clone_account: true to additional_settings if detached_clone_account? is true' do
      allow(account).to receive(:detached_clone_account?).and_return(true)
      expect(account).to receive(:build_account_additional_settings).with(hash_including(additional_settings: hash_including(detached_clone_account: true)))
      signup.send(:build_account_additional_settings)
    end

    it 'adds er_rbac_platform_integration: true to additional_settings if rbac_platform_integration_redis_enabled? is true' do
      allow(signup).to receive(:rbac_platform_integration_redis_enabled?).and_return(true)
      expect(account).to receive(:append_flags).with(array_including('er_rbac_platform_integration'))
      signup.send(:build_account_additional_settings)
    end

    context 'when temp_features is present' do
      it 'appends temp_features to the additional flags' do
        signup.temp_features = %w[itam_powered_from_device42]
        expect(account).to receive(:append_flags).with(array_including('itam_powered_from_device42'))
        signup.send(:build_account_additional_settings)
      end
    end

    context 'when temp_features is blank' do
      it 'does not append any temp_features to the additional flags' do
        signup.temp_features = nil
        expect(account).to receive(:append_flags).with(
          satisfy { |flags| (%w[itam_powered_from_device42] & flags).empty? }
        )
        signup.send(:build_account_additional_settings)
      end
    end

    context 'when aloha_signup is true' do
      before do
        allow(signup).to receive(:aloha_signup).and_return(true)
        allow(signup).to receive(:memoized_redis_keys).and_return(Hash.new(false))
        allow(signup).to receive(:msp_freshid_signup?).and_return(false)
        allow(WorkspaceStrategies::Helpers::AccountSignup).to receive(:fetch).with('msp_account?', account_mode: account.mode).and_return(false)
        allow(Erm).to receive(:enable_for_new_signups?).and_return(false)
        allow(Erm).to receive_message_chain(:config, :temporary_features).and_return({})
        allow(BaseRedis).to receive(:set_key)
      end
    end
  end

  describe '#set_signup_via_aloha_redis_key' do
    let(:signup) { described_class.new }
    let(:aloha_account) { instance_double(Account, id: 42_001) }

    before do
      allow(signup).to receive(:account).and_return(aloha_account)
    end

    it 'sets account-specific signup_via_aloha Redis keys with TTL' do
      expected_key = Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: 42_001 }
      complete_key = Redis::RedisKeys::SIGNUP_VIA_ALOHA_COMPLETE % { account_id: 42_001 }
      expect(BaseRedis).to receive(:set_key_and_expiry).with(expected_key, '1', Signup::SIGNUP_VIA_ALOHA_REDIS_TTL).ordered
      expect(BaseRedis).to receive(:set_key_and_expiry).with(complete_key, '1', Signup::SIGNUP_VIA_ALOHA_REDIS_TTL).ordered
      signup.send(:set_signup_via_aloha_redis_key)
    end
  end

  describe '#set_esm_cloud_type' do
    let(:signup) { described_class.new }

    context 'when esm_essentials_signup is true' do
      before do
        allow(signup).to receive(:esm_essentials_signup).and_return(true)
      end

      it 'sets current cloud type to esm' do
        expect(::Subscription::CloudTypes.esm?).to be(false)
        signup.send(:set_esm_cloud_type)
        expect(::Subscription::CloudTypes.esm?).to be(true)
      end
    end

    context 'when esm_essentials_signup is false' do
      before do
        allow(signup).to receive(:esm_essentials_signup).and_return(false)
      end

      it 'does not set cloud type' do
        expect(::Subscription::CloudTypes.esm?).to be(false)
        signup.send(:set_esm_cloud_type)
        expect(::Subscription::CloudTypes.esm?).to be(false)
      end
    end
  end

  describe '#build_primary_email' do
    let(:signup) { described_class.new }
    let(:primary_email_config) { instance_double('EmailConfig', :workspace_id= => nil) }

    before do
      allow(signup).to receive(:account).and_return(@account)
      allow(@account).to receive(:primary_email_config).and_return(primary_email_config)
      allow(signup).to receive(:populate_primary_email)
      allow(@account).to receive(:full_domain).and_return('test.freshservice.com')
    end

    context 'when account is not MSP and is ESM cloud type' do
      before do
        allow(@account).to receive(:msp?).and_return(false)
        ::Subscription::CloudTypes.set_current_as(:esm)
        allow(signup).to receive(:essentials_template).and_return('help')
      end

      it 'uses essentials template' do
        expect(signup).to receive(:populate_primary_email).with('help@test.freshservice.com')
        expect(primary_email_config).to receive(:workspace_id=).with(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        signup.send(:build_primary_email)
      end
    end

    context 'essentials template' do
      it 'essentials template if template_type present ' do
        signup.cloud_type_params = { 'name' => Subscription::CLOUD_TYPES[:esm], 'template_type' => 'legal' }
        expect(signup.send(:essentials_template)).to eq('legal')
      end

      it 'essentials template if template_type is all_purpose ' do
        signup.cloud_type_params = { 'name' => Subscription::CLOUD_TYPES[:esm], 'template_type' => 'all_purpose' }
        expect(signup.send(:essentials_template)).to eq(MailboxConstants::ESM_DEFAULT_MAILBOX_NAME)
      end

      it 'essentials template if template_type is not present ' do
        signup.cloud_type_params = { 'name' => Subscription::CLOUD_TYPES[:esm] }
        expect(signup.send(:essentials_template)).to eq(MailboxConstants::ESM_ACTIVATION_MAILBOX_NAME)
      end

      it 'essentials template if cloud_type_params is nil ' do
        signup.cloud_type_params = nil
        expect(signup.send(:essentials_template)).to eq(MailboxConstants::ESM_ACTIVATION_MAILBOX_NAME)
      end
    end

    context 'when account is not MSP and is not ESM cloud type' do
      before do
        allow(account).to receive(:msp?).and_return(false)
        ::Subscription::CloudTypes.set_current_as(:itsm)
      end

      it 'uses template type by ID' do
        expected_template = Workspace::TEMPLATE_TYPE_BY_ID[1]
        expect(signup).to receive(:populate_primary_email).with("#{expected_template}@test.freshservice.com")
        expect(primary_email_config).to receive(:workspace_id=).with(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        signup.send(:build_primary_email)
      end
    end
  end

  describe '#itsm_default_plan' do
    let(:signup) { described_class.new }

    context 'when cloud_type_params name is esm' do
      before do
        allow(signup).to receive(:cloud_type_params).and_return({ 'name' => Subscription::CLOUD_TYPES[:esm] })
      end

      it 'returns essentials plan' do
        result = signup.send(:itsm_default_plan)
        expect(result).to eq(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro])
      end
    end
  end

  describe '#set_custom_features' do
    let(:signup) { described_class.new }
    let(:custom_features) { ['route_iq'] }

    before do
      RequestStore.store[:account_custom_features] = nil
    end

    after do
      RequestStore.store[:account_custom_features] = nil
    end

    context 'when custom_features is present' do
      before do
        allow(signup).to receive(:custom_features).and_return(custom_features)
      end

      it 'sets custom features in thread-local storage' do
        signup.send(:set_custom_features)
        expect(RequestStore.store[:account_custom_features]).to eq(custom_features)
      end
    end

    context 'when custom_features is an empty array' do
      before do
        allow(signup).to receive(:custom_features).and_return([])
      end
      it 'does not modify thread-local storage due to early return' do
        original_value = RequestStore.store[:account_custom_features]
        signup.send(:set_custom_features)
        expect(RequestStore.store[:account_custom_features]).to eq(original_value)
      end
    end
  end

  describe '#new_features' do
    let(:signup) { described_class.new }

    context 'when NEW_SIGNUP_SERVICE_CATALOG_SEED_V2 redis key is true' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_SERVICE_CATALOG_SEED_V2).and_return(true)
        allow(NewFeature).to receive(:set_id)
        allow(signup).to receive(:memoized_redis_keys).and_return({ Redis::RedisKeys::NEW_SIGNUP_SERVICE_CATALOG_SEED_V2 => true })
      end

      it 'sets service_catalog_seed_v2 feature' do
        signup.send(:set_feature_account_id)
        expect(NewFeature).to have_received(:set_id).with(:service_catalog_seed_v2, account.id)
      end
    end

    context 'when NEW_SIGNUP_SERVICE_CATALOG_SEED_V2 redis key is not present' do
      before do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::NEW_SIGNUP_SERVICE_CATALOG_SEED_V2).and_return(false)
        allow(NewFeature).to receive(:set_id)
        allow(signup).to receive(:memoized_redis_keys).and_return({})
      end

      it 'does not set service_catalog_seed_v2 feature' do
        signup.send(:set_feature_account_id)
        expect(NewFeature).not_to have_received(:set_id).with(:service_catalog_seed_v2, account.id)
      end
    end
  end

  describe '#sync_default_admin_user_role_to_fid' do
    let(:signup) { described_class.new }
    let(:user) { instance_double('User') }
    let(:user_role1) { instance_double('UserRole') }
    let(:user_role2) { instance_double('UserRole') }

    before do
      allow(signup).to receive(:user).and_return(user)
    end

    context 'when user has multiple user_roles' do
      before do
        allow(user).to receive(:user_roles).and_return([user_role1, user_role2])
      end

      it 'calls create_freshid_user_role_mapping on each user role' do
        expect(user_role1).to receive(:create_freshid_user_role_mapping)
        expect(user_role2).to receive(:create_freshid_user_role_mapping)
        signup.send(:sync_default_admin_user_role_to_fid)
      end
    end

    context 'when user has single user_role' do
      before do
        allow(user).to receive(:user_roles).and_return([user_role1])
      end

      it 'calls create_freshid_user_role_mapping on the user role' do
        expect(user_role1).to receive(:create_freshid_user_role_mapping)
        signup.send(:sync_default_admin_user_role_to_fid)
      end
    end

    context 'when user has no user_roles' do
      before do
        allow(user).to receive(:user_roles).and_return([])
      end

      it 'does not call create_freshid_user_role_mapping' do
        expect(user_role1).not_to receive(:create_freshid_user_role_mapping)
        signup.send(:sync_default_admin_user_role_to_fid)
      end
    end

    context 'when an exception occurs' do
      let(:account) { instance_double('Account', id: 123) }
      let(:error) { StandardError.new('FreshID sync failed') }

      before do
        allow(signup).to receive(:account).and_return(account)
        allow(user).to receive(:user_roles).and_return([user_role1])
        allow(user_role1).to receive(:create_freshid_user_role_mapping).and_raise(error)
      end

      it 'logs the error with account id and message' do
        expect(Rails.logger).to receive(:error).with('Error occurred while syncing default admin user role to FID, Acc ID: 123, Msg: FreshID sync failed')
        signup.send(:sync_default_admin_user_role_to_fid)
      end
    end
  end

  describe '#sync_global_workspace_mapping_to_freshid' do
    let(:signup) { described_class.new }
    let(:user) { instance_double('User') }

    before do
      allow(signup).to receive(:user).and_return(user)
    end

    it 'calls sync_workspace_mappings_for_user with the user' do
      expect(WorkspacePrivilege).to receive(:sync_workspace_mappings_for_user).with(user)
      signup.send(:sync_global_workspace_mapping_to_freshid)
    end
  end

  describe '#apply_itam_policy' do
    context 'when itim_enabled? is true' do
      before do
        allow(signup).to receive(:itim_enabled?).and_return(true)
        allow(signup).to receive(:enable_itim_features)
        allow(SidekiqWorker).to receive(:enqueue_in)
        allow(User).to receive(:current).and_return(double(id: 1))
        signup.source_account_id = nil
      end

      context 'when account is not cloned, not sandbox, and not thread-clone' do
        before do
          allow(account).to receive(:cloned_account?).and_return(false)
          allow(account).to receive(:sandbox_account?).and_return(false)
          Thread.current[:account_clone] = nil
        end

        it 'calls enable_itim_features and enqueues AccountCreateWorker' do
          expect(signup).to receive(:enable_itim_features)
          expect(SidekiqWorker).to receive(:enqueue_in).with(
            2.seconds, Device42::AccountCreateWorker,
            hash_including(sandbox_account: nil)
          )
          signup.send(:apply_itam_policy)
        end
      end

      context 'when account is a cloned account' do
        before do
          allow(account).to receive(:cloned_account?).and_return(true)
          allow(account).to receive(:sandbox_account?).and_return(false)
          Thread.current[:account_clone] = nil
        end

        it 'skips enable_itim_features but still enqueues AccountCreateWorker' do
          expect(signup).not_to receive(:enable_itim_features)
          expect(SidekiqWorker).to receive(:enqueue_in).with(
            2.seconds, Device42::AccountCreateWorker,
            hash_including(sandbox_account: true)
          )
          signup.send(:apply_itam_policy)
        end
      end

      context 'when account is a sandbox account' do
        before do
          allow(account).to receive(:cloned_account?).and_return(false)
          allow(account).to receive(:sandbox_account?).and_return(true)
          Thread.current[:account_clone] = nil
        end

        it 'skips enable_itim_features but still enqueues AccountCreateWorker' do
          expect(signup).not_to receive(:enable_itim_features)
          expect(SidekiqWorker).to receive(:enqueue_in).with(
            2.seconds, Device42::AccountCreateWorker,
            hash_including(sandbox_account: true)
          )
          signup.send(:apply_itam_policy)
        end
      end

      context 'when Thread.current[:account_clone] is truthy' do
        before do
          allow(account).to receive(:cloned_account?).and_return(false)
          allow(account).to receive(:sandbox_account?).and_return(false)
          Thread.current[:account_clone] = true
        end

        after { Thread.current[:account_clone] = nil }

        it 'skips enable_itim_features but still enqueues AccountCreateWorker' do
          expect(signup).not_to receive(:enable_itim_features)
          expect(SidekiqWorker).to receive(:enqueue_in).with(
            2.seconds, Device42::AccountCreateWorker,
            hash_including(sandbox_account: true)
          )
          signup.send(:apply_itam_policy)
        end
      end
    end

    context 'when itim_enabled? is false' do
      before do
        allow(signup).to receive(:itim_enabled?).and_return(false)
        allow(SidekiqWorker).to receive(:enqueue_in)
      end

      context 'when itim_signup? is true' do
        before do
          allow(signup).to receive(:itim_signup?).and_return(true)
          allow(signup).to receive(:signup_plan_name).and_return(:enterprise)
          allow(account).to receive(:seed_itam_features)
        end

        it 'calls disable_itim_flag and pouplate_native_itam_features' do
          expect(account).to receive(:clear_itam_powered_from_device42!)
          expect(account).to receive(:clear_account_additional_settings_from_cache)
          expect(account).to receive(:seed_itam_features)
          signup.send(:apply_itam_policy)
        end
      end

      context 'when itim_signup? is false and plan is enterprise' do
        before do
          allow(signup).to receive(:itim_signup?).and_return(false)
          allow(signup).to receive(:signup_plan_name).and_return(:enterprise)
          allow(account).to receive(:seed_itam_features)
        end

        it 'calls pouplate_native_itam_features' do
          expect(account).to receive(:seed_itam_features)
          signup.send(:apply_itam_policy)
        end
      end

      context 'when itim_signup? is false and plan is not enterprise' do
        before do
          allow(signup).to receive(:itim_signup?).and_return(false)
          allow(signup).to receive(:signup_plan_name).and_return(:businessteampro)
        end

        it 'does not call pouplate_native_itam_features' do
          expect(account).not_to receive(:seed_itam_features)
          signup.send(:apply_itam_policy)
        end
      end
    end
  end

  describe '#blocked_itim_in_mamsp?' do
    context 'when account has no organisation' do
      before do
        allow(account).to receive(:organisation).and_return(nil)
      end

      it 'returns false' do
        expect(signup.send(:blocked_itim_in_mamsp?)).to be false
      end
    end

    context 'when account has organisation' do
      let(:organisation) { instance_double('Organisation', domain: 'org.example.com') }

      before do
        allow(account).to receive(:organisation).and_return(organisation)
      end

      context 'when allowed_to_add_multi_account_feature? is false' do
        before do
          allow(signup).to receive(:allowed_to_add_multi_account_feature?).and_return(false)
        end

        it 'returns false without checking itim_enabled_for_all_org_multi_account_msp?' do
          expect(account).not_to receive(:itim_enabled_for_all_org_multi_account_msp?)
          expect(signup.send(:blocked_itim_in_mamsp?)).to be false
        end
      end

      context 'when allowed_to_add_multi_account_feature? is true' do
        before do
          allow(signup).to receive(:allowed_to_add_multi_account_feature?).and_return(true)
        end

        context 'when itim is enabled for all org multi account msp' do
          before do
            allow(account).to receive(:itim_enabled_for_all_org_multi_account_msp?).with('org.example.com').and_return(true)
          end

          it 'returns false' do
            expect(signup.send(:blocked_itim_in_mamsp?)).to be false
          end
        end

        context 'when itim is not enabled for all org multi account msp' do
          before do
            allow(account).to receive(:itim_enabled_for_all_org_multi_account_msp?).with('org.example.com').and_return(false)
          end

          it 'returns true' do
            expect(signup.send(:blocked_itim_in_mamsp?)).to be true
          end
        end
      end
    end
  end

  describe '#disable_itim_flag' do
    it 'clears itam_powered_from_device42 and account additional settings cache' do
      expect(account).to receive(:clear_itam_powered_from_device42!)
      expect(account).to receive(:clear_account_additional_settings_from_cache)
      signup.send(:disable_itim_flag)
    end
  end

  describe '#skip_freshid_user_create' do
    let(:signup) { described_class.new }
    let(:user) { instance_double('User', email: 'admin@example.com') }
    let(:fid_user) { double('fid_user') }

    before do
      allow(signup).to receive(:user).and_return(user)
      allow(signup).to receive(:org_domain).and_return('org.example.com')
      allow(signup).to receive(:freshid_user_id).and_return('fid-user-1')
      allow(user).to receive(:skip_freshid=)
      allow(Rails.logger).to receive(:info)
    end

    context 'when no Freshid user exists for the email' do
      before do
        allow(Freshid::V2::Models::User).to receive(:find_by_email).with('admin@example.com', 'org.example.com').and_return(nil)
      end

      it 'sets skip_freshid on user and does not sync from Freshid' do
        expect(user).to receive(:skip_freshid=).with(true)
        expect(user).not_to receive(:sync_profile_from_freshid)
        expect(user).not_to receive(:freshid_user_id=)
        signup.skip_freshid_user_create
      end
    end

    context 'when a Freshid user exists for the email' do
      before do
        allow(Freshid::V2::Models::User).to receive(:find_by_email).with('admin@example.com', 'org.example.com').and_return(fid_user)
        allow(user).to receive(:sync_profile_from_freshid)
        allow(user).to receive(:freshid_user_id=)
      end

      it 'syncs profile from Freshid and assigns freshid_user_id' do
        expect(user).to receive(:skip_freshid=).with(true)
        expect(user).to receive(:sync_profile_from_freshid).with(fid_user)
        expect(user).to receive(:freshid_user_id=).with('fid-user-1')
        signup.skip_freshid_user_create
      end
    end
  end

  describe '#set_freshid_v2_aloha_signup_params' do
    let(:signup) { described_class.new }
    let(:account) { instance_double('Account') }

    before do
      allow(signup).to receive(:account).and_return(account)
      signup.freshid_account_id = 'acc-1'
      signup.freshid_bundle_id = 'bundle-1'
      signup.organisation_id = 'org-1'
      signup.org_name = 'Test Org'
      signup.org_domain = 'org.example.com'
      allow(account).to receive(:freshid_account_id=)
      allow(account).to receive(:freshid_bundle_id=)
      allow(account).to receive(:set_freshid_v2_aloha_signup_params)
    end

    it 'assigns Freshid ids on account and delegates Aloha org setup' do
      expect(account).to receive(:freshid_account_id=).with('acc-1')
      expect(account).to receive(:freshid_bundle_id=).with('bundle-1')
      expect(account).to receive(:set_freshid_v2_aloha_signup_params).with('org-1', 'Test Org', 'org.example.com', 'acc-1')
      signup.send(:set_freshid_v2_aloha_signup_params)
    end
  end

  describe '#update_more_sso_configured_in_portal' do
    let(:signup) { described_class.new }
    let(:main_portal) { instance_double('Portal') }
    let(:account) { instance_double('Account', main_portal: main_portal) }

    before do
      allow(signup).to receive(:account).and_return(account)
    end

    context 'when aloha_signup is falsy' do
      before do
        allow(signup).to receive(:aloha_signup).and_return(false)
      end

      it 'updates SSO configuration on the main portal' do
        expect(main_portal).to receive(:check_and_update_more_sso_configured)
        signup.send(:update_more_sso_configured_in_portal)
      end
    end

    context 'when aloha_signup is truthy' do
      before do
        allow(signup).to receive(:aloha_signup).and_return(true)
      end

      it 'does not update SSO configuration on the main portal' do
        expect(main_portal).not_to receive(:check_and_update_more_sso_configured)
        signup.send(:update_more_sso_configured_in_portal)
      end
    end
  end
end
