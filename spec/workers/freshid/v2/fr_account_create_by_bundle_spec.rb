# frozen_string_literal: true

require 'spec_helper'

describe Freshid::V2::FrAccountCreateByBundle do

  it 'should have account with new-gen project management' do
    begin
      freshid_account = @account.make_current
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { freshrelease_account_domain: 'test.padayappa.in' }.to_json, content_type: 'application/json', status: 200 })
      allow_any_instance_of(Freshid::V2::RequestHandler).to receive(:send_with_client_creds_auth).and_return(Freshid::V2::ResponseHandler.new({ bundle: { id: 'FAKEBUNDLEID' } }, nil, false))
      freshid_account.make_current
      Sidekiq::Testing.inline! do
        Freshid::V2::FrAccountCreateByBundle.perform_async({ organisation_id: Faker::Number.digit,
                                                             org_domain: Faker::Internet.domain_word,
                                                             account_domain: freshid_account.full_domain,
                                                             account_id: freshid_account.id,
                                                             pod_region: PodConfig['CURRENT_REGION'],
                                                             user_id: freshid_account.agents.first.user.id, is_upgrade: true })
      end
    ensure
      Account.reset_current
    end
  end

  it 'create freshid account with ITSM cloud type' do
    begin
      @account.subscription.resync_bundle_id = true
      @account.subscription.save(validate: false)
      freshid_account = @account.make_current
      freshid_account.freshid_bundle_id = nil
      BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, -1)
      NewFeature.clear(:freshid_v2_cloudtype)
      NewFeature.set_id(:freshid_v2_cloudtype, -1 )
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { freshrelease_account_domain: 'test2.padayappa.in' }.to_json, content_type: 'application/json', status: 200 })
      allow_any_instance_of(Freshid::V2::RequestHandler).to receive(:send_with_client_creds_auth).and_return(Freshid::V2::ResponseHandler.new({ bundle: { id: 'FAKEBUNDLEID2' } }, nil, false))
      freshid_account.make_current
      Sidekiq::Testing.inline! do
        Freshid::V2::FrAccountCreateByBundle.perform_async({ organisation_id: Faker::Number.digit,
                                                             org_domain: Faker::Internet.domain_word,
                                                             account_domain: freshid_account.full_domain,
                                                             account_id: freshid_account.id,
                                                             pod_region: PodConfig['CURRENT_REGION'],
                                                             user_id: freshid_account.agents.first.user.id, is_upgrade: true })
      end
      expect((freshid_account.freshid_bundle_id == 'FAKEBUNDLEID2') && freshid_account.installed_applications&.first.present?).to eq(true)
    ensure
      Account.reset_current
    end
  end

  it 'create freshid account with ESM cloud type if freshid_bundle_id is nil' do
    begin
      @account.account_additional_settings.update_additional_settings({failed_fr_bundle_id: 'FAKEBUNDLEID3'})
      freshid_account = @account.reload.make_current
      freshid_account.freshid_bundle_id = nil
      BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, -1)
      prev_plan = @account.subscription.subscription_plan
      @account.subscription.plan = SubscriptionPlan.find_by(name: SubscriptionPlan::SUBSCRIPTION_PLANS[:businessteampro])
      NewFeature.clear(:freshid_v2_cloudtype)
      NewFeature.set_id(:freshid_v2_cloudtype, -1 )
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { freshrelease_account_domain: 'test2.padayappa.in' }.to_json, content_type: 'application/json', status: 200 })
      allow_any_instance_of(Freshid::V2::RequestHandler).to receive(:send_with_client_creds_auth).and_return(Freshid::V2::ResponseHandler.new({ bundle: { id: 'FAKEBUNDLEID3' } }, nil, false))
      freshid_account.make_current
      Sidekiq::Testing.inline! do
        Freshid::V2::FrAccountCreateByBundle.perform_async({ organisation_id: Faker::Number.digit,
                                                             org_domain: Faker::Internet.domain_word,
                                                             account_domain: freshid_account.full_domain,
                                                             account_id: freshid_account.id,
                                                             pod_region: PodConfig['CURRENT_REGION'],
                                                             user_id: freshid_account.agents.first.user.id, is_upgrade: true })
      end
      @account.subscription.plan = prev_plan
      expect((freshid_account.freshid_bundle_id == 'FAKEBUNDLEID3') && freshid_account.installed_applications&.first.present?).to eq(true)
    ensure
      Account.reset_current
    end
  end

  it 'should not create new bundle if freshid_bundle_id is already present' do
    begin
      @account.freshid_bundle_id = 'FAKEBUNDLEID2'
      @account.save(validate: false)
      freshid_account = @account.reload.make_current
      BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, -1)
      @account.subscription.plan = SubscriptionPlan.find_by(name: SubscriptionPlan::SUBSCRIPTION_PLANS[:businessteampro])
      @account.subscription.resync_bundle_id = true
      @account.subscription.save(validate: false)
      NewFeature.clear(:freshid_v2_cloudtype)
      NewFeature.set_id(:freshid_v2_cloudtype, -1 )
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { freshrelease_account_domain: 'test2.padayappa.in' }.to_json, content_type: 'application/json', status: 200 })
      allow_any_instance_of(Freshid::V2::RequestHandler).to receive(:send_with_client_creds_auth).and_return(Freshid::V2::ResponseHandler.new({ bundle: { id: 'FAKEBUNDLEID3' } }, nil, false))
      freshid_account.make_current
      Sidekiq::Testing.inline! do
        Freshid::V2::FrAccountCreateByBundle.perform_async({ organisation_id: Faker::Number.digit,
                                                             org_domain: Faker::Internet.domain_word,
                                                             account_domain: freshid_account.full_domain,
                                                             account_id: freshid_account.id,
                                                             pod_region: PodConfig['CURRENT_REGION'],
                                                             user_id: freshid_account.agents.first.user.id, is_upgrade: true })
      end
      expect(freshid_account.freshid_bundle_id == 'FAKEBUNDLEID2').to eq(true)
    ensure
      Account.reset_current
    end
  end

  it 'should not create new bundle if freshid_bundle_id is already present and additional_settings is nil' do
    begin
      @account.account_additional_settings.additional_settings = {}
      @account.account_additional_settings.save(validate: false)
      freshid_account = @account.reload.make_current
      BaseRedis.set_key(Itil::RedisKeys::USE_CIRCUIT_BREAKER, -1)
      prev_plan = @account.subscription.subscription_plan
      @account.subscription.plan = SubscriptionPlan.find_by(name: SubscriptionPlan::SUBSCRIPTION_PLANS[:businessteampro])
      NewFeature.clear(:freshid_v2_cloudtype)
      NewFeature.set_id(:freshid_v2_cloudtype, -1 )
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({ text: { freshrelease_account_domain: 'test2.padayappa.in' }.to_json, content_type: 'application/json', status: 200 })
      allow_any_instance_of(Freshid::V2::RequestHandler).to receive(:send_with_client_creds_auth).and_return(Freshid::V2::ResponseHandler.new({ bundle: { id: 'FAKEBUNDLEID3' } }, nil, false))
      freshid_account.make_current
      Sidekiq::Testing.inline! do
        Freshid::V2::FrAccountCreateByBundle.perform_async({ organisation_id: Faker::Number.digit,
                                                             org_domain: Faker::Internet.domain_word,
                                                             account_domain: freshid_account.full_domain,
                                                             account_id: freshid_account.id,
                                                             pod_region: PodConfig['CURRENT_REGION'],
                                                             user_id: freshid_account.agents.first.user.id, is_upgrade: true })
      end
      @account.subscription.plan = prev_plan
      expect(freshid_account.freshid_bundle_id == 'FAKEBUNDLEID3').to eq(true)
    ensure
      Account.reset_current
    end
  end

  it 'should notify error while freshrelease account creation' do
    begin
      freshid_account = @account.make_current

      expect do
        Freshid::V2::FrAccountCreateByBundle.notify_error(freshid_account, 'args' => [{ organisation_id: Faker::Number.digit,
                                                                                        org_domain: Faker::Internet.domain_word,
                                                                                        account_domain: freshid_account.full_domain,
                                                                                        account_id: freshid_account.id,
                                                                                        pod_region: PodConfig['CURRENT_REGION'],
                                                                                        user_id: freshid_account.agents.first.user.id }]
        )
        Freshid::V2::FrAccountCreateByBundle.destroy_fr_feature(freshid_account)
      end.not_to raise_error
    ensure
      Account.reset_current
    end
  end

  describe '#enable_erm_flags' do
    let(:worker) { described_class.new }
    let(:temporary_features) do
      {
        feature_with_fr_owner_enabled: {
          'display_name' => 'Feature With FR Owner Enabled',
          'description' => 'Test feature',
          'release_tag' => 'Nov_2024',
          'type' => 'temporary',
          'migration' => false,
          'owners' => [:freshrelease, :freshservice]
        },
        feature_with_fr_owner_disabled: {
          'display_name' => 'Feature With FR Owner Disabled',
          'description' => 'Test feature',
          'release_tag' => 'Nov_2024',
          'type' => 'temporary',
          'migration' => false,
          'owners' => [:freshrelease, :freshservice]
        },
        feature_without_fr_owner: {
          'display_name' => 'Feature Without FR Owner',
          'description' => 'Test feature',
          'release_tag' => 'Nov_2024',
          'type' => 'temporary',
          'migration' => false,
          'owners' => [:freshservice, :feature_management]
        },
        another_feature_with_fr_owner_enabled: {
          'display_name' => 'Another Feature With FR Owner Enabled',
          'description' => 'Test feature',
          'release_tag' => 'Nov_2024',
          'type' => 'temporary',
          'migration' => false,
          'owners' => [:freshrelease]
        }
      }
    end

    before do
      @account.make_current
      worker.instance_variable_set(:@current_account, @account)
      allow(Erm.config).to receive(:temporary_features).and_return(temporary_features)
    end

    after do
      Account.reset_current
    end

    context 'when feature has freshrelease owner and is enabled for new signups' do
      before do
        allow(Erm).to receive(:enable_for_new_signups?).with(:feature_with_fr_owner_enabled, @account.mode, false, account_plan: @account.subscription_from_cache&.plan_canon_name).and_return(true)
        allow(Erm).to receive(:enable_for_new_signups?).with(:feature_with_fr_owner_disabled, @account.mode, false, account_plan: @account.subscription_from_cache&.plan_canon_name).and_return(false)
        allow(Erm).to receive(:enable_for_new_signups?).with(:feature_without_fr_owner, @account.mode, false, account_plan: @account.subscription_from_cache&.plan_canon_name).and_return(true)
        allow(Erm).to receive(:enable_for_new_signups?).with(:another_feature_with_fr_owner_enabled, @account.mode, false, account_plan: @account.subscription_from_cache&.plan_canon_name).and_return(true)
      end

      it 'enables only features with freshrelease owner that are enabled for new signups' do
        expect(Erm).to receive(:enable).with(feature: :feature_with_fr_owner_enabled, level: 'account', account_id: @account.id)
        expect(Erm).to receive(:enable).with(feature: :another_feature_with_fr_owner_enabled, level: 'account', account_id: @account.id)
        expect(Erm).not_to receive(:enable).with(feature: :feature_with_fr_owner_disabled, level: 'account', account_id: @account.id)
        expect(Erm).not_to receive(:enable).with(feature: :feature_without_fr_owner, level: 'account', account_id: @account.id)

        worker.send(:enable_erm_flags)
      end
    end

    context 'when feature has freshrelease owner but is not enabled for new signups' do
      before do
        allow(Erm).to receive(:enable_for_new_signups?).and_return(false)
      end

      it 'does not enable any features' do
        expect(Erm).not_to receive(:enable)

        worker.send(:enable_erm_flags)
      end
    end

    context 'when feature does not have freshrelease owner' do
      before do
        allow(Erm).to receive(:enable_for_new_signups?).and_return(true)
        allow(Erm.config).to receive(:temporary_features).and_return({
          feature_without_fr_owner: {
            'owners' => [:freshservice, :feature_management]
          }
        })
      end

      it 'does not enable any features' do
        expect(Erm).not_to receive(:enable)

        worker.send(:enable_erm_flags)
      end
    end

    context 'when no features match both conditions' do
      before do
        allow(Erm.config).to receive(:temporary_features).and_return({
          feature_with_fr_owner_disabled: {
            'owners' => [:freshrelease]
          },
          feature_without_fr_owner_enabled: {
            'owners' => [:freshservice]
          }
        })
        allow(Erm).to receive(:enable_for_new_signups?).with(:feature_with_fr_owner_disabled, @account.mode, false, account_plan: @account.subscription_from_cache&.plan_canon_name).and_return(false)
        allow(Erm).to receive(:enable_for_new_signups?).with(:feature_without_fr_owner_enabled, @account.mode, false, account_plan: @account.subscription_from_cache&.plan_canon_name).and_return(true)
      end

      it 'does not enable any features' do
        expect(Erm).not_to receive(:enable)

        worker.send(:enable_erm_flags)
      end
    end

    context 'when subscription_from_cache is nil' do
      before do
        allow(Erm.config).to receive(:temporary_features).and_return({
          feature_with_fr_owner_enabled: {
            'owners' => [:freshrelease]
          }
        })
        allow(@account).to receive(:subscription_from_cache).and_return(nil)
      end

      it 'calls enable_for_new_signups with nil account_plan when subscription_from_cache is nil' do
        expect(Erm).to receive(:enable_for_new_signups?).with(:feature_with_fr_owner_enabled, @account.mode, false, account_plan: nil).and_return(true)
        expect(Erm).to receive(:enable).with(feature: :feature_with_fr_owner_enabled, level: 'account', account_id: @account.id)

        worker.send(:enable_erm_flags)
      end
    end
  end

  context 'with ESM cloud' do
    let(:worker) { described_class.new }
    before do
      ::Subscription::CloudTypes.set_current_as(:esm)
    end

    it 'appends cloud_type in account creation params' do
      worker.instance_variable_set(:@current_account, @account)
      worker.instance_variable_set(:@current_user, @agent)
      subscription_plan = instance_double(SubscriptionPlan, name: :pro)
      subscription = instance_double(Subscription, cloud_type: :esm, subscription_plan: subscription_plan)
      allow(@account).to receive(:subscription).and_return(subscription)
      params = worker.send(:prepare_fr_account_params, {})
      expect(params['cloud_type']).to eq(:esm)
    end

    it 'uses ESM core roles for cloud type roles' do
      old_role1 = instance_double(Role, name: 'Business Agent', default?: true)
      old_role2 = instance_double(Role, name: 'Business Team Supervisor', default?: true)
      ba_role = Helpdesk::Roles::ESSENTIAL_CORE_ROLES[1]
      bt_supervisor_role = Helpdesk::Roles::ESSENTIALS_DEFAULT_ROLES[0]
      expect(Role).to receive(:privileges_mask).with(ba_role[1])
      expect(Role).to receive(:privileges_mask).with(bt_supervisor_role[1])
      worker.send(:migrate_to_new_gen_pm_roles, [old_role1, old_role2])
    end
  end

  context 'with ITSM cloud' do
    let(:worker) { described_class.new }
    before do
      ::Subscription::CloudTypes.set_current_as(:itsm)
    end

    it 'constructs subscription params' do
      worker.instance_variable_set(:@current_account, @account)
      worker.instance_variable_set(:@current_user, @agent)
      subscription_plan = instance_double(SubscriptionPlan, name: :pro)
      subscription = instance_double(Subscription, cloud_type: :esm, subscription_plan: subscription_plan)
      allow(@account).to receive(:subscription).and_return(subscription)
      params = worker.send(:prepare_fr_account_params, {})
      expect(params[:plan]).to eq(:pro)
      expect(params['cloud_type']).to eq(nil)
    end

    it 'uses ESM core roles for cloud type roles' do
      old_role1 = instance_double(Role, name: 'IT Agent', default?: true)
      old_role2 = instance_double(Role, name: 'Change Manager', default?: true)
      ba_role = Helpdesk::Roles::ESM_CORE_ROLES[1]
      bt_supervisor_role = Helpdesk::Roles::OTHER_DEFAULT_ESM_ROLES[1]
      expect(Role).to receive(:privileges_mask).with(ba_role[1])
      expect(Role).to receive(:privileges_mask).with(bt_supervisor_role[1])
      worker.send(:migrate_to_new_gen_pm_roles, [old_role1, old_role2])
    end

    it 'includes Executive Insights role when flag is enabled' do
      allow(Account.current).to receive(:er_executive_role?).and_return(true)
      old_executive_insights_role = instance_double(
        Role,
        name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME,
        default?: true,
        abilities: Itil::RolesConstants::EXECUTIVE_INSIGHTS
      )

      executive_insights_role_definition = Helpdesk::Roles::OTHER_DEFAULT_ESM_ROLES.find do |role|
        role[0] == Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME
      end

      expect(executive_insights_role_definition).to be_present
      expect(Role).to receive(:privileges_mask).with(executive_insights_role_definition[1])
      worker.send(:migrate_to_new_gen_pm_roles, [old_executive_insights_role])
    end

    it 'excludes Executive Insights role when flag is disabled' do
      allow(Account.current).to receive(:er_executive_role?).and_return(false)
      old_executive_insights_role = instance_double(
        Role,
        name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME,
        default?: true,
        abilities: []
      )

      expect(Role).not_to receive(:privileges_mask)
      worker.send(:migrate_to_new_gen_pm_roles, [old_executive_insights_role])
    end
  end
end
