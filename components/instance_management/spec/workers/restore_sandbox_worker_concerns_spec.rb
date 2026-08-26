# frozen_string_literal: true
require 'rails_helper'

RSpec.describe InstanceManagement::RestoreSandboxWorker, type: :worker, instance_management: true do
  before_all do
    Account.class_eval { attr_accessor :shared_secret } unless Account.instance_methods.include?(:shared_secret=)
  end

  let(:worker) { described_class.new }
  let(:prod_account) { @account }
  let(:sandbox_account) { FactoryBot.create(:account) }
  let(:sandbox_instance) do
    FactoryBot.create(
      :cloned_instance,
      parent_account_id: prod_account.id,
      source_account_id: prod_account.id,
      cloned_account_id: sandbox_account.id,
      status: InstanceManagement::ClonedInstance.statuses[:soft_deleted],
      additional_data: {
        'original_domain' => 'acme.freshservice.com',
        'new_domain' => 'tmp-domain',
        'deleted_via' => 'suspension'
      }
    )
  end

  before do
    allow_any_instance_of(Account).to receive(:valid_subscription?).and_return(true)
    allow_any_instance_of(Account).to receive(:valid_plan?).and_return(true)
    allow_any_instance_of(Account).to receive(:valid_payment_info?).and_return(true)

    mock_subscription_plan = double('SubscriptionPlan', canon_name: 'free', id: 1)

    allow_any_instance_of(Account).to receive(:build_subscription) do |account, **args|
      subscription = account.subscription
      unless subscription
        subscription = Subscription.new(account_id: account.id)
        subscription.subscription_plan_id = mock_subscription_plan.id
        allow(subscription).to receive(:subscription_plan).and_return(mock_subscription_plan)
      end
      if args[:plan].is_a?(Integer)
        subscription.subscription_plan_id = args[:plan]
      elsif args[:plan]
        subscription.subscription_plan = args[:plan]
      end
      unless subscription.subscription_plan_id
        subscription.subscription_plan_id = mock_subscription_plan.id
        allow(subscription).to receive(:subscription_plan).and_return(mock_subscription_plan)
      end
      subscription
    end

    allow_any_instance_of(Account).to receive(:subscription_from_cache) do |account|
      subscription = account.subscription
      unless subscription
        subscription = Subscription.new(account_id: account.id)
        subscription.subscription_plan_id = mock_subscription_plan.id
        allow(subscription).to receive(:subscription_plan).and_return(mock_subscription_plan)
      end
      unless subscription.subscription_plan_id
        subscription.subscription_plan_id = mock_subscription_plan.id
        allow(subscription).to receive(:subscription_plan).and_return(mock_subscription_plan)
      end
      allow(subscription).to receive(:cloud_type).and_return({ 'name' => 'itsm' })
      subscription
    end

    allow(Subscription::CloudTypes).to receive(:esm?).and_return(false)
    allow_any_instance_of(Account).to receive(:create_bundle_and_update_account).and_return(true)
    allow_any_instance_of(Account).to receive(:populate_features).and_return(true)
    allow_any_instance_of(Account).to receive(:push_to_central_v2).and_return(nil)
    allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)
    allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
  end

  describe 'SandboxRestorationConcern' do
    describe '#verify_subscription_and_feature_availability' do
      it 'returns true when all conditions are met' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        allow(prod_account).to receive(:subscription).and_return(double(active?: true, trial?: false, enterprise_plan?: true))
        allow(prod_account).to receive(:instance_management_enabled?).and_return(true)

        result = worker.send(:verify_subscription_and_feature_availability, prod_account.id)
        expect(result).to be(true)
      end

      it 'returns false when subscription is not active or trial' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        subscription_double = double(active?: false, trial?: false, enterprise_plan?: true, state: 'suspended')
        allow(prod_account).to receive(:subscription).and_return(subscription_double)
        allow(prod_account).to receive(:instance_management_enabled?).and_return(true)
        expect(Rails.logger).to receive(:warn).with(/Sandbox restoration skipped: Production account subscription is not active/)

        result = worker.send(:verify_subscription_and_feature_availability, prod_account.id)
        expect(result).to be(false)
      end

      it 'returns false when instance management is not enabled' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        allow(prod_account).to receive(:subscription).and_return(double(active?: true, trial?: false, enterprise_plan?: true))
        allow(prod_account).to receive(:instance_management_enabled?).and_return(false)
        expect(Rails.logger).to receive(:warn).with(/Sandbox restoration skipped: Instance Management feature is not enabled/)

        result = worker.send(:verify_subscription_and_feature_availability, prod_account.id)
        expect(result).to be(false)
      end

      it 'returns false when account is not on enterprise plan' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        allow(prod_account).to receive(:subscription).and_return(double(active?: true, trial?: false, enterprise_plan?: false))
        allow(prod_account).to receive(:instance_management_enabled?).and_return(true)
        expect(Rails.logger).to receive(:info).with(/Sandbox restoration skipped: Account.*is not on Enterprise plan/)

        result = worker.send(:verify_subscription_and_feature_availability, prod_account.id)
        expect(result).to be(false)
      end

      it 'handles errors gracefully' do
        allow(Sharding).to receive(:select_shard_of).and_raise(StandardError.new('Test error'))
        expect(Rails.logger).to receive(:error).with(/Failed to verify subscription state/)

        result = worker.send(:verify_subscription_and_feature_availability, prod_account.id)
        expect(result).to be(false)
      end
    end

    describe '#build_sandbox_restoration_fields' do
      let(:update_user) { double('User', email: 'user@example.com') }

      before do
        allow(sandbox_instance).to receive(:update_user).and_return(update_user)
        allow(AppConfig).to receive(:[]).with(:base_domain).and_return({ Rails.env => 'freshservice.com' })
      end

      it 'handles missing original_domain' do
        sandbox_instance.update!(additional_data: { 'new_domain' => 'tmp-domain' })

        fields = worker.send(:build_sandbox_restoration_fields, sandbox_instance.reload)

        expect(fields[:existing_domain]).to eq('tmp-domain.freshservice.com')
        expect(fields[:old_domain]).to be_nil
        expect(fields[:old_full_domain]).to be_nil
      end

      it 'handles missing new_domain' do
        sandbox_instance.update!(additional_data: { 'original_domain' => 'acme.freshservice.com' })

        fields = worker.send(:build_sandbox_restoration_fields, sandbox_instance.reload)

        expect(fields[:existing_domain]).to be_nil
        expect(fields[:old_domain]).to eq('acme')
        expect(fields[:old_full_domain]).to eq('acme.freshservice.com')
      end

      it 'uses environment-based suffix when original_domain has no dot' do
        sandbox_instance.update!(additional_data: { 'original_domain' => 'acme', 'new_domain' => 'tmp-domain' })

        fields = worker.send(:build_sandbox_restoration_fields, sandbox_instance.reload)

        expect(fields[:existing_domain]).to eq('tmp-domain.freshservice.com')
      end
    end
  end

  describe 'DomainOrgMappingConcern' do
    describe '#change_domain' do
      it 'calls ServiceObjects::Account::ChangeUrl and validates domain' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
        allow(sandbox_account).to receive(:make_current)
        allow(Account).to receive(:reset_current_account)
        allow(ServiceObjects::Account::ChangeUrl).to receive(:new).and_return(double(perform: [true, {}]))
        domain_mapping = double(domain: 'acme.freshservice.com')
        allow(DomainMapping).to receive(:find_by).with(account_id: sandbox_account.id).and_return(domain_mapping)
        allow(MemcacheKeys).to receive(:delete_from_cache)

        result = worker.send(:change_domain, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme', 'acme.freshservice.com')
        expect(result).to be(true)
      end

      it 'calls validate_and_clear_domain_cache when response is successful (covers line 17)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
        allow(sandbox_account).to receive(:make_current)
        allow(Account).to receive(:reset_current_account)
        allow(ServiceObjects::Account::ChangeUrl).to receive(:new).and_return(double(perform: [true, {}]))
        domain_mapping = double(domain: 'acme.freshservice.com')
        allow(DomainMapping).to receive(:find_by).with(account_id: sandbox_account.id).and_return(domain_mapping)
        allow(MemcacheKeys).to receive(:delete_from_cache)

        expect(worker).to receive(:validate_and_clear_domain_cache).with(sandbox_account.id, 'acme.freshservice.com', 'tmp-domain.freshservice.com').and_return(true)

        result = worker.send(:change_domain, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme', 'acme.freshservice.com')
        expect(result).to be(true)
      end

      it 'executes line 17 by actually calling validate_and_clear_domain_cache without stubbing' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
        allow(sandbox_account).to receive(:make_current)
        allow(Account).to receive(:reset_current_account)
        allow(ServiceObjects::Account::ChangeUrl).to receive(:new).and_return(double(perform: [true, {}]))
        domain_mapping = double(domain: 'acme.freshservice.com')
        allow(DomainMapping).to receive(:find_by).with(account_id: sandbox_account.id).and_return(domain_mapping)
        allow(MemcacheKeys).to receive(:delete_from_cache).with('tmp-domain.freshservice.com')
        allow(MemcacheKeys).to receive(:delete_from_cache).with('acme.freshservice.com')
        expect(Rails.logger).to receive(:info).with('Changing Domain....').ordered
        expect(Rails.logger).to receive(:info).with(/Domain change Done/).ordered
        expect(Rails.logger).to receive(:info).with('Validating domain change').ordered
        expect(Rails.logger).to receive(:info).with('Validating old domain success..').ordered

        result = worker.send(:change_domain, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme', 'acme.freshservice.com')
        expect(result).to be(true)
      end

      it 'returns false when domain_map domain does not match old_full_domain (covers line 25)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
        allow(sandbox_account).to receive(:make_current)
        allow(Account).to receive(:reset_current_account)
        allow(ServiceObjects::Account::ChangeUrl).to receive(:new).and_return(double(perform: [true, {}]))
        domain_mapping = double(domain: 'different-domain.freshservice.com')
        allow(DomainMapping).to receive(:find_by).with(account_id: sandbox_account.id).and_return(domain_mapping)

        result = worker.send(:change_domain, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme', 'acme.freshservice.com')
        expect(result).to be(false)
      end

      it 'returns false when domain_map is nil (covers line 25)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
        allow(sandbox_account).to receive(:make_current)
        allow(Account).to receive(:reset_current_account)
        allow(ServiceObjects::Account::ChangeUrl).to receive(:new).and_return(double(perform: [true, {}]))
        allow(DomainMapping).to receive(:find_by).with(account_id: sandbox_account.id).and_return(nil)

        result = worker.send(:change_domain, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme', 'acme.freshservice.com')
        expect(result).to be(false)
      end

      it 'does not call validate_and_clear_domain_cache when response[0] is false (covers line 17)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
        allow(sandbox_account).to receive(:make_current)
        allow(Account).to receive(:reset_current_account)
        allow(ServiceObjects::Account::ChangeUrl).to receive(:new).and_return(double(perform: [false, {}]))
        expect(worker).not_to receive(:validate_and_clear_domain_cache)

        result = worker.send(:change_domain, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme', 'acme.freshservice.com')
        expect(result).to be(false)
      end

      it 'handles errors in validate_and_clear_domain_cache (covers lines 32-33)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
        allow(sandbox_account).to receive(:make_current)
        allow(Account).to receive(:reset_current_account)
        allow(ServiceObjects::Account::ChangeUrl).to receive(:new).and_return(double(perform: [true, {}]))
        allow(DomainMapping).to receive(:find_by).and_raise(StandardError.new('Test error'))
        expect(Rails.logger).to receive(:info).with('Changing Domain....').ordered
        expect(Rails.logger).to receive(:info).with(/Domain change Done/).ordered
        expect(Rails.logger).to receive(:info).with('Validating domain change').ordered
        expect(Rails.logger).to receive(:error).with('change_domain error: "Test error"').ordered

        result = worker.send(:change_domain, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme', 'acme.freshservice.com')
        expect(result).to be(false)
      end

      it 'handles errors when MemcacheKeys.delete_from_cache raises error (covers lines 32-33)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
        allow(sandbox_account).to receive(:make_current)
        allow(Account).to receive(:reset_current_account)
        allow(ServiceObjects::Account::ChangeUrl).to receive(:new).and_return(double(perform: [true, {}]))
        domain_mapping = double(domain: 'acme.freshservice.com')
        allow(DomainMapping).to receive(:find_by).with(account_id: sandbox_account.id).and_return(domain_mapping)
        allow(MemcacheKeys).to receive(:delete_from_cache).and_raise(StandardError.new('Cache error'))
        expect(Rails.logger).to receive(:info).with('Changing Domain....').ordered
        expect(Rails.logger).to receive(:info).with(/Domain change Done/).ordered
        expect(Rails.logger).to receive(:info).with('Validating domain change').ordered
        expect(Rails.logger).to receive(:error).with('change_domain error: "Cache error"').ordered

        result = worker.send(:change_domain, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme', 'acme.freshservice.com')
        expect(result).to be(false)
      end

      it 'returns false when domain validation fails' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
        allow(sandbox_account).to receive(:make_current)
        allow(Account).to receive(:reset_current_account)
        allow(ServiceObjects::Account::ChangeUrl).to receive(:new).and_return(double(perform: [true, {}]))
        domain_mapping = double(domain: 'wrong-domain.freshservice.com')
        allow(DomainMapping).to receive(:find_by).with(account_id: sandbox_account.id).and_return(domain_mapping)

        result = worker.send(:change_domain, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme', 'acme.freshservice.com')
        expect(result).to be(false)
      end

      it 'handles errors gracefully' do
        allow(Sharding).to receive(:select_shard_of).and_raise(StandardError.new('Test error'))
        allow_any_instance_of(Account).to receive(:sync_extensions_fid).and_return(nil)
        allow_any_instance_of(Account).to receive(:enqueue_seed_data).and_return(nil)

        expect do
          worker.send(:change_domain, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme', 'acme.freshservice.com')
        end.to raise_error(StandardError, 'Test error')
      end
    end

    describe '#create_org_mapping' do
      let(:organisation) { double('Organisation', domain: 'org-domain', id: 456) }

      before do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        allow(prod_account).to receive(:make_current)
        allow(prod_account).to receive(:organisation).and_return(organisation)
      end

      it 'restores org mapping successfully' do
        allow(Sharding).to receive(:admin_select_shard_of).and_yield
        allow(ActiveRecord::Base).to receive(:transaction).and_yield
        account = double('Account', full_domain: 'acme.freshservice.com', org_domain: nil, id: 123)
        allow(Account).to receive(:find_by).with(full_domain: 'acme.freshservice.com').and_return(account)
        allow(account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(account)
        end
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:org_domain=)
        allow(account).to receive(:org_domain).and_return(nil)
        users_relation = double('UsersRelation')
        user = double('User', make_current: true)
        allow(user).to receive(:set_freshid_v2_signup_params).and_return(true)
        allow(users_relation).to receive(:find_by).with(email: 'user@example.com').and_return(user)
        allow(account).to receive(:users).and_return(users_relation)
        allow(account).to receive(:set_freshid_v2_signup_params).and_return(true)
        allow(account).to receive(:organisation=)
        allow(account).to receive(:save).and_return(true)
        allow(account).to receive(:organisation).and_return(organisation)
        org_accounts_relation = double('OrgAccountsRelation')
        org_account = double('OrgAccount', update: true)
        allow(org_accounts_relation).to receive(:find_by).with(account_id: account.id).and_return(org_account)
        allow(org_accounts_relation).to receive(:inspect).and_return('[]')
        allow(organisation).to receive(:org_accounts).and_return(org_accounts_relation)
        allow(MemcacheKeys).to receive(:key).and_return('test_key')
        allow(MemcacheKeys).to receive(:delete_from_cache)

        result = worker.send(:create_org_mapping, prod_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
        expect(result).to be(true)
      end

      it 'calls set_freshid_v2_signup_params and make_current when user exists (covers lines 71-72)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        allow(prod_account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(prod_account)
        end
        allow(prod_account).to receive(:organisation).and_return(organisation)
        allow(Sharding).to receive(:admin_select_shard_of) do |*_args, &block|
          block ? block.call : nil
        end
        allow(ActiveRecord::Base).to receive(:transaction) do |&block|
          block ? block.call : nil
        end
        account = double('Account', full_domain: 'acme.freshservice.com', org_domain: nil, id: 123)
        allow(Account).to receive(:find_by).with(full_domain: 'acme.freshservice.com').and_return(account)
        allow(account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(account)
        end
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:org_domain=)
        allow(account).to receive(:org_domain).and_return(nil)
        users_relation = double('UsersRelation')
        user = double('User')
        expect(user).to receive(:make_current)
        allow(users_relation).to receive(:find_by).with(email: 'user@example.com').and_return(user)
        allow(account).to receive(:users).and_return(users_relation)
        expect(account).to receive(:set_freshid_v2_signup_params).with(user, nil)
        allow(account).to receive(:organisation=)
        allow(account).to receive(:save).and_return(true)
        allow(account).to receive(:organisation).and_return(organisation)
        org_accounts_relation = double('OrgAccountsRelation')
        org_account = double('OrgAccount', update: true)
        allow(org_accounts_relation).to receive(:find_by).with(account_id: account.id).and_return(org_account)
        allow(org_accounts_relation).to receive(:inspect).and_return('[]')
        allow(organisation).to receive(:org_accounts).and_return(org_accounts_relation)
        allow(MemcacheKeys).to receive(:key).with(:organisation_by_account_id, anything).and_return('test_key')
        allow(MemcacheKeys).to receive(:delete_from_cache)

        result = worker.send(:create_org_mapping, prod_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
        expect(result).to be(true)
      end

      it 'skips set_freshid_v2_signup_params and make_current when user is nil (covers lines 71-72)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        allow(prod_account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(prod_account)
        end
        allow(prod_account).to receive(:organisation).and_return(organisation)
        allow(Sharding).to receive(:admin_select_shard_of) do |*_args, &block|
          block ? block.call : nil
        end
        allow(ActiveRecord::Base).to receive(:transaction) do |&block|
          block ? block.call : nil
        end
        account = double('Account', full_domain: 'acme.freshservice.com', org_domain: nil, id: 123)
        allow(Account).to receive(:find_by).with(full_domain: 'acme.freshservice.com').and_return(account)
        allow(account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(account)
        end
        allow(account).to receive(:org_domain=)
        allow(account).to receive(:org_domain).and_return(nil)
        users_relation = double('UsersRelation')
        allow(users_relation).to receive(:find_by).with(email: 'user@example.com').and_return(nil)
        allow(account).to receive(:users).and_return(users_relation)
        expect(account).not_to receive(:set_freshid_v2_signup_params)
        allow(account).to receive(:organisation=)
        allow(account).to receive(:save).and_return(true)
        allow(account).to receive(:organisation).and_return(organisation)
        org_accounts_relation = double('OrgAccountsRelation')
        org_account = double('OrgAccount', update: true)
        allow(org_accounts_relation).to receive(:find_by).with(account_id: account.id).and_return(org_account)
        allow(org_accounts_relation).to receive(:inspect).and_return('[]')
        allow(organisation).to receive(:org_accounts).and_return(org_accounts_relation)
        allow(MemcacheKeys).to receive(:key).with(:organisation_by_account_id, anything).and_return('test_key')
        allow(MemcacheKeys).to receive(:delete_from_cache)

        result = worker.send(:create_org_mapping, prod_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
        expect(result).to be(true)
      end

      it 'updates org_account when it exists (covers line 82)' do
        allow(Sharding).to receive(:admin_select_shard_of).and_yield
        allow(ActiveRecord::Base).to receive(:transaction).and_yield
        account = double('Account', full_domain: 'acme.freshservice.com', org_domain: nil, id: 123)
        allow(Account).to receive(:find_by).with(full_domain: 'acme.freshservice.com').and_return(account)
        allow(account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(account)
        end
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:org_domain=)
        allow(account).to receive(:org_domain).and_return(nil)
        users_relation = double('UsersRelation')
        user = double('User', make_current: true)
        allow(user).to receive(:set_freshid_v2_signup_params).and_return(true)
        allow(users_relation).to receive(:find_by).with(email: 'user@example.com').and_return(user)
        allow(account).to receive(:users).and_return(users_relation)
        allow(account).to receive(:set_freshid_v2_signup_params).and_return(true)
        allow(account).to receive(:organisation=)
        allow(account).to receive(:save).and_return(true)
        allow(account).to receive(:organisation).and_return(organisation)
        org_accounts_relation = double('OrgAccountsRelation')
        org_account = double('OrgAccount')
        expect(org_account).to receive(:update).with(org_id: organisation.id).and_return(true)
        allow(org_accounts_relation).to receive(:find_by).with(account_id: account.id).and_return(org_account)
        allow(org_accounts_relation).to receive(:inspect).and_return('[]')
        allow(organisation).to receive(:org_accounts).and_return(org_accounts_relation)
        allow(MemcacheKeys).to receive(:key).and_return('test_key')
        allow(MemcacheKeys).to receive(:delete_from_cache)

        result = worker.send(:create_org_mapping, prod_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
        expect(result).to be(true)
      end

      it 'executes line 82 by updating org_account when org_account exists (covers line 82)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        allow(prod_account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(prod_account)
        end
        allow(prod_account).to receive(:organisation).and_return(organisation)
        allow(Sharding).to receive(:admin_select_shard_of) do |*_args, &block|
          block ? block.call : nil
        end
        allow(ActiveRecord::Base).to receive(:transaction) do |&block|
          block ? block.call : nil
        end
        account = double('Account', full_domain: 'acme.freshservice.com', org_domain: nil, id: 123)
        allow(Account).to receive(:find_by).with(full_domain: 'acme.freshservice.com').and_return(account)
        allow(account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(account)
        end
        allow(account).to receive(:org_domain=)
        allow(account).to receive(:org_domain).and_return(nil)
        users_relation = double('UsersRelation')
        user = double('User', make_current: true)
        allow(user).to receive(:set_freshid_v2_signup_params).and_return(true)
        allow(users_relation).to receive(:find_by).with(email: 'user@example.com').and_return(user)
        allow(account).to receive(:users).and_return(users_relation)
        allow(account).to receive(:set_freshid_v2_signup_params).and_return(true)
        allow(account).to receive(:organisation=)
        allow(account).to receive(:save).and_return(true)
        allow(account).to receive(:organisation).and_return(organisation)
        org_accounts_relation = double('OrgAccountsRelation')
        org_account = double('OrgAccount')
        expect(Rails.logger).to receive(:info).with(/prod_account_id org/).ordered
        expect(Rails.logger).to receive(:info).with('Restoring org mapping').ordered
        expect(Rails.logger).to receive(:info).with(/sb_account_id org/).at_least(:once).ordered
        expect(Rails.logger).to receive(:info).with(/Sandbox org account/).ordered
        expect(org_account).to receive(:update).with(org_id: organisation.id).and_return(true)
        allow(org_accounts_relation).to receive(:find_by).with(account_id: account.id).and_return(org_account)
        allow(org_accounts_relation).to receive(:inspect).and_return('[]')
        allow(organisation).to receive(:org_accounts).and_return(org_accounts_relation)
        expect(Rails.logger).to receive(:info).with(/Validate org mapping/).ordered
        expect(Rails.logger).to receive(:info).with('Org mapping restore done.....').ordered
        allow(MemcacheKeys).to receive(:key).with(:organisation_by_account_id, anything).and_return('test_key')
        allow(MemcacheKeys).to receive(:delete_from_cache)

        result = worker.send(:create_org_mapping, prod_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
        expect(result).to be(true)
      end

      it 'skips update when org_account is nil but account.organisation exists (covers line 82)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        allow(prod_account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(prod_account)
        end
        allow(prod_account).to receive(:organisation).and_return(organisation)
        allow(Sharding).to receive(:admin_select_shard_of) do |*_args, &block|
          block ? block.call : nil
        end
        allow(ActiveRecord::Base).to receive(:transaction) do |&block|
          block ? block.call : nil
        end
        account = double('Account', full_domain: 'acme.freshservice.com', org_domain: nil, id: 123)
        allow(Account).to receive(:find_by).with(full_domain: 'acme.freshservice.com').and_return(account)
        allow(account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(account)
        end
        allow(account).to receive(:org_domain=)
        allow(account).to receive(:org_domain).and_return(nil)
        users_relation = double('UsersRelation')
        user = double('User', make_current: true)
        allow(user).to receive(:set_freshid_v2_signup_params).and_return(true)
        allow(users_relation).to receive(:find_by).with(email: 'user@example.com').and_return(user)
        allow(account).to receive(:users).and_return(users_relation)
        allow(account).to receive(:set_freshid_v2_signup_params).and_return(true)
        allow(account).to receive(:organisation=)
        allow(account).to receive(:save).and_return(true)
        allow(account).to receive(:organisation).and_return(organisation)
        org_accounts_relation = double('OrgAccountsRelation')
        allow(org_accounts_relation).to receive(:find_by).with(account_id: account.id).and_return(nil)
        allow(org_accounts_relation).to receive(:inspect).and_return('[]')
        allow(organisation).to receive(:org_accounts).and_return(org_accounts_relation)
        allow(MemcacheKeys).to receive(:key).with(:organisation_by_account_id, anything).and_return('test_key')
        allow(MemcacheKeys).to receive(:delete_from_cache)

        result = worker.send(:create_org_mapping, prod_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
        expect(result).to be(true)
      end

      it 'creates org_account when account organisation is nil (covers lines 83-84)' do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        allow(prod_account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(prod_account)
        end
        allow(prod_account).to receive(:organisation).and_return(organisation)
        allow(Sharding).to receive(:admin_select_shard_of) do |*_args, &block|
          block ? block.call : nil
        end
        allow(ActiveRecord::Base).to receive(:transaction) do |&block|
          block ? block.call : nil
        end
        account = double('Account', full_domain: 'acme.freshservice.com', org_domain: nil, id: 123)
        allow(Account).to receive(:find_by).with(full_domain: 'acme.freshservice.com').and_return(account)
        allow(account).to receive(:make_current) do
          allow(Account).to receive(:current).and_return(account)
        end
        allow(account).to receive(:org_domain=)
        allow(account).to receive(:org_domain).and_return(nil)
        users_relation = double('UsersRelation')
        user = double('User', make_current: true)
        allow(user).to receive(:set_freshid_v2_signup_params).and_return(true)
        allow(users_relation).to receive(:find_by).with(email: 'user@example.com').and_return(user)
        allow(account).to receive(:users).and_return(users_relation)
        allow(account).to receive(:set_freshid_v2_signup_params).with(user, nil)
        allow(account).to receive(:organisation=)
        allow(account).to receive(:save).and_return(true)
        allow(account).to receive(:organisation).and_return(nil)
        org_accounts_relation = double('OrgAccountsRelation')
        expect(org_accounts_relation).to receive(:create!).with(account_id: account.id).and_return(double('OrgAccount'))
        allow(org_accounts_relation).to receive(:inspect).and_return('[]')
        allow(organisation).to receive(:org_accounts).and_return(org_accounts_relation)
        allow(MemcacheKeys).to receive(:key).with(:organisation_by_account_id, anything).and_return('test_key')
        allow(MemcacheKeys).to receive(:delete_from_cache)

        result = worker.send(:create_org_mapping, prod_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
        expect(result).to be(true)
      end

      it 'handles errors gracefully' do
        allow(Sharding).to receive(:admin_select_shard_of).and_raise(StandardError.new('Test error'))
        expect(Rails.logger).to receive(:error).with(/create_org_mapping error/)

        result = worker.send(:create_org_mapping, prod_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
        expect(result).to be(false)
      end
    end
  end

  describe 'KairosDeletionConcern' do
    describe '#delete_kairos_job' do
      before do
        allow(Sharding).to receive(:select_shard_of).and_yield
        allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
        allow(prod_account).to receive(:make_current)
        allow(ActsAsTenant).to receive(:current_tenant=)
        allow(Account).to receive(:reset_current)
        allow(ActsAsTenant).to receive(:current_tenant=).with(nil)
      end

      it 'performs kairos dequeue and verifies deletion' do
        kairos_scheduler = double('KairosScheduler')
        allow(Scheduler::KairosScheduler).to receive(:new).and_return(kairos_scheduler)
        allow(kairos_scheduler).to receive(:perform)
        allow(RestClient::Request).to receive(:execute).and_return(double(body: '{}'))

        result = worker.send(:delete_kairos_job, prod_account.id, sandbox_account.id, sandbox_instance.id, KairosWrapper::HIGH_RPM)
        expect(result).to be(true)
      end

      it 'handles kairos verification errors gracefully' do
        kairos_scheduler = double('KairosScheduler')
        allow(Scheduler::KairosScheduler).to receive(:new).and_return(kairos_scheduler)
        allow(kairos_scheduler).to receive(:perform)
        allow(Utils::TaggedLogger).to receive(:info).with(anything, anything).and_call_original
        allow(RestClient::Request).to receive(:execute).and_raise(StandardError.new('Test error'))
        expect(Utils::TaggedLogger).to receive(:info).with(/Exception =/)

        result = worker.send(:delete_kairos_job, prod_account.id, sandbox_account.id, sandbox_instance.id, KairosWrapper::HIGH_RPM)
        expect(result).to be(true)
      end
    end
  end

  describe 'FreshidRestorationConcern' do
    describe '#enable_freshid_org_creation' do
      it 'calls enable_org_creation' do
        allow_any_instance_of(Account).to receive(:sync_extensions_fid).and_return(nil)
        allow(worker).to receive(:enable_org_creation)
        allow(Rails.logger).to receive(:info).and_call_original
        expect(Rails.logger).to receive(:info).with(/creating freshid account/)
        expect(Rails.logger).to receive(:info).with(/freshid account creation done/)

        worker.send(:enable_freshid_org_creation, sandbox_account)
      end
    end

    describe '#update_freshid_account_and_mappings' do
      let(:freshid_account) { double('FreshidAccount', id: 123) }
      let(:user) { double('User', email: 'user@example.com') }

      it 'updates freshid account and mappings successfully' do
        allow(worker).to receive(:update_existing_freshid_account)
        allow(Freshid::V2::Models::Account).to receive(:find_by_domain).and_return(freshid_account)
        allow(worker).to receive(:update_account_freshid_mappings).and_return(true)

        result = worker.send(:update_freshid_account_and_mappings, sandbox_account, 'tmp-domain.freshservice.com', 'acme.freshservice.com', user, sandbox_account.id)
        expect(result).to be(true)
      end

      it 'returns false when freshid account is not found' do
        allow(worker).to receive(:update_existing_freshid_account)
        allow(Freshid::V2::Models::Account).to receive(:find_by_domain).and_return(nil)

        result = worker.send(:update_freshid_account_and_mappings, sandbox_account, 'tmp-domain.freshservice.com', 'acme.freshservice.com', user, sandbox_account.id)
        expect(result).to be(false)
      end
    end

    describe '#update_existing_freshid_account' do
      it 'updates freshid account with v2_params (covers lines 26-28)' do
        existing_freshid_account = double('FreshidAccount')
        old_full_domain = 'acme.freshservice.com'
        allow(Freshid::V2::Models::Account).to receive(:find_by_domain).with('tmp-domain.freshservice.com', 'org-domain').and_return(existing_freshid_account)
        protocol = 'https'
        path = '/support/login'
        expected_url = "#{protocol}://#{old_full_domain}#{path}"
        expect(existing_freshid_account).to receive(:update).with({ domain: old_full_domain, url: expected_url }, 'org-domain')

        worker.send(:update_existing_freshid_account, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'org-domain')
      end

      it 'handles nil freshid_account gracefully (covers line 28)' do
        allow(Freshid::V2::Models::Account).to receive(:find_by_domain).with('tmp-domain.freshservice.com', 'org-domain').and_return(nil)

        expect { worker.send(:update_existing_freshid_account, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'org-domain') }.not_to raise_error
      end
    end

    describe '#update_account_freshid_mappings' do
      let(:freshid_account) { double('FreshidAccount', id: 123) }
      let(:user) { double('User', email: 'user@example.com') }

      it 'updates account and mappings (covers lines 32-36)' do
        expect(sandbox_account).to receive(:update).with(freshid_account_id: freshid_account.id)
        expect(worker).to receive(:update_org_account_freshid_id).with(sandbox_account.id, freshid_account.id)
        expect(worker).to receive(:update_freshid_user_mapping).with(user, sandbox_account)
        expect(worker).to receive(:update_user_mapping).with(sandbox_account)
        expect(worker).to receive(:clear_cache).with(sandbox_account.id, sandbox_account.full_domain)

        worker.send(:update_account_freshid_mappings, sandbox_account, freshid_account, user, sandbox_account.id)
      end

      it 'skips update_freshid_user_mapping when user is nil (covers line 34)' do
        expect(sandbox_account).to receive(:update).with(freshid_account_id: freshid_account.id)
        expect(worker).to receive(:update_org_account_freshid_id).with(sandbox_account.id, freshid_account.id)
        expect(worker).not_to receive(:update_freshid_user_mapping)
        expect(worker).to receive(:update_user_mapping).with(sandbox_account)
        expect(worker).to receive(:clear_cache).with(sandbox_account.id, sandbox_account.full_domain)

        worker.send(:update_account_freshid_mappings, sandbox_account, freshid_account, nil, sandbox_account.id)
      end
    end

    describe '#update_org_account_freshid_id' do
      it 'updates org_account when it exists (covers lines 40-41)' do
        org_account = double('OrgAccount')
        allow(OrgAccount).to receive(:find_by).with(account_id: sandbox_account.id).and_return(org_account)
        expect(org_account).to receive(:update).with(freshid_account_id: 123)

        worker.send(:update_org_account_freshid_id, sandbox_account.id, 123)
      end

      it 'does not update when org_account is nil' do
        allow(OrgAccount).to receive(:find_by).with(account_id: sandbox_account.id).and_return(nil)

        expect { worker.send(:update_org_account_freshid_id, sandbox_account.id, 123) }.not_to raise_error
      end
    end

    describe '#update_freshid_user_mapping' do
      let(:user) { double('User', email: 'user@example.com', freshid_uuid: 'uuid-123') }

      it 'updates freshid user mapping (covers lines 45-50)' do
        freshid_user = double('FreshidUser')
        allow(Freshid::V2::Models::User).to receive(:new).with(id: 'uuid-123').and_return(freshid_user)
        allow(sandbox_account).to receive(:organisation_domain).and_return('org-domain')
        allow(sandbox_account).to receive(:freshid_account_id).and_return(123)
        expect(freshid_user).to receive(:update).with({}, 'org-domain', false, { account_identifier: '123', show_in_omnibar: true })

        worker.send(:update_freshid_user_mapping, user, sandbox_account)
      end
    end

    describe '#enable_org_creation' do
      it 'calls create_freshid_account and update_account_with_freshid_details (covers lines 54-57)' do
        account_creator = double('AccountCreator', success?: true, account: double(id: 123))
        expect(worker).to receive(:create_freshid_account).with(sandbox_account, 'org-domain').and_return(account_creator)
        expect(worker).to receive(:update_account_with_freshid_details).with(sandbox_account, account_creator)

        worker.send(:enable_org_creation, sandbox_account, 'org-domain')
      end

      it 'returns early when account_creator is nil' do
        expect(worker).to receive(:create_freshid_account).with(sandbox_account, 'org-domain').and_return(nil)
        expect(worker).not_to receive(:update_account_with_freshid_details)

        worker.send(:enable_org_creation, sandbox_account, 'org-domain')
      end
    end

    describe '#create_freshid_account' do
      it 'returns account_creator when successful (covers lines 61-63)' do
        account_creator = double('AccountCreator', success?: true)
        allow(Freshid::V2::AccountCreator).to receive(:new).and_return(account_creator)
        allow(sandbox_account).to receive(:freshid_attributes).and_return({})
        allow(account_creator).to receive(:create_in_existing_org).with({}, 'org-domain')

        result = worker.send(:create_freshid_account, sandbox_account, 'org-domain')
        expect(result).to eq(account_creator)
      end

      it 'calls handle_existing_freshid_account when not successful (covers lines 65, 68-75)' do
        account_creator = double('AccountCreator', success?: false)
        allow(Freshid::V2::AccountCreator).to receive(:new).and_return(account_creator)
        allow(sandbox_account).to receive(:freshid_attributes).and_return({})
        allow(account_creator).to receive(:create_in_existing_org).with({}, 'org-domain')
        allow(sandbox_account).to receive(:full_domain).and_return('test.freshservice.com')
        freshid_account = double('FreshidAccount')
        allow(Freshid::V2::Models::Account).to receive(:find_by_domain).with('test.freshservice.com', 'org-domain').and_return(freshid_account)
        organisation_hash = { id: 456 }
        allow(Freshid::V2::Models::Organisation).to receive(:find_by).with(domain: 'org-domain').and_return(organisation_hash)
        organisation = double('Organisation')
        allow(Freshid::V2::Models::Organisation).to receive(:new).with(organisation_hash).and_return(organisation)
        allow(account_creator).to receive(:organisation=).with(organisation)
        allow(account_creator).to receive(:account=).with(freshid_account)
        allow(account_creator).to receive(:organisation).and_return(organisation)
        allow(account_creator).to receive(:account).and_return(freshid_account)

        result = worker.send(:create_freshid_account, sandbox_account, 'org-domain')
        expect(result).to eq(account_creator)
      end

      it 'returns nil when freshid_account is blank (covers line 70)' do
        account_creator = double('AccountCreator', success?: false)
        allow(Freshid::V2::AccountCreator).to receive(:new).and_return(account_creator)
        allow(sandbox_account).to receive(:freshid_attributes).and_return({})
        allow(account_creator).to receive(:create_in_existing_org).with({}, 'org-domain')
        allow(sandbox_account).to receive(:full_domain).and_return('test.freshservice.com')
        allow(Freshid::V2::Models::Account).to receive(:find_by_domain).with('test.freshservice.com', 'org-domain').and_return(nil)

        result = worker.send(:create_freshid_account, sandbox_account, 'org-domain')
        expect(result).to be_nil
      end
    end

    describe '#update_account_with_freshid_details' do
      it 'updates account and logs details (covers lines 79-84)' do
        account_creator = double('AccountCreator', account: double(id: 123))
        allow(sandbox_account).to receive(:update).with(freshid_account_id: 123)
        allow(sandbox_account).to receive(:reload)
        allow(sandbox_account).to receive(:clear_organisation_from_cache)
        allow(sandbox_account).to receive(:organisation).and_return(double('Organisation'))
        expect(Rails.logger).to receive(:info).with(/New freshid account id/)
        expect(Rails.logger).to receive(:info).with(/Old organisation/)
        expect(Rails.logger).to receive(:info).with(/New organisation/)

        worker.send(:update_account_with_freshid_details, sandbox_account, account_creator)
      end

      it 'logs nil organisation when account.organisation is nil (covers line 89)' do
        account_creator = double('AccountCreator', account: double(id: 123))
        allow(sandbox_account).to receive(:update).with(freshid_account_id: 123)
        allow(sandbox_account).to receive(:reload)
        allow(sandbox_account).to receive(:clear_organisation_from_cache)
        allow(sandbox_account).to receive(:organisation).and_return(nil)
        expect(Rails.logger).to receive(:info).with(/New freshid account id/).ordered
        expect(Rails.logger).to receive(:info).with(/Old organisation/).ordered
        expect(Rails.logger).to receive(:info).with(/New organisation/).ordered

        worker.send(:update_account_with_freshid_details, sandbox_account, account_creator)
      end
    end

    describe '#update_user_mapping' do
      it 'processes users and logs results (covers lines 93-99)' do
        user1 = double('User', email: 'user1@example.com', deleted: false)
        user2 = double('User', email: 'user2@example.com', deleted: false)
        users_relation = double('UsersRelation')
        allow(sandbox_account).to receive(:all_users).and_return(users_relation)
        allow(users_relation).to receive(:where).with('deleted=0').and_return(users_relation)
        allow(users_relation).to receive(:find_each).with(batch_size: 500).and_yield(user1).and_yield(user2)
        allow(sandbox_account).to receive(:organisation_domain).and_return('org-domain')
        allow(worker).to receive(:process_user_mapping).with(user1, 'org-domain', anything)
        allow(worker).to receive(:process_user_mapping).with(user2, 'org-domain', anything)
        expect(Rails.logger).to receive(:info).with(/Auth created count/)
        expect(Rails.logger).to receive(:info).with(/Auth updated count/)
        expect(Rails.logger).to receive(:info).with(/freshid_uid updated count/)

        worker.send(:update_user_mapping, sandbox_account)
      end

      it 'skips users with blank email (covers line 95)' do
        user1 = double('User', email: 'user1@example.com', deleted: false)
        user2 = double('User', email: '', deleted: false)
        user3 = double('User', email: nil, deleted: false)
        users_relation = double('UsersRelation')
        allow(sandbox_account).to receive(:all_users).and_return(users_relation)
        allow(users_relation).to receive(:where).with('deleted=0').and_return(users_relation)
        allow(users_relation).to receive(:find_each).with(batch_size: 500).and_yield(user1).and_yield(user2).and_yield(user3)
        allow(sandbox_account).to receive(:organisation_domain).and_return('org-domain')
        allow(worker).to receive(:process_user_mapping).with(user1, 'org-domain', anything)
        expect(worker).not_to receive(:process_user_mapping).with(user2, anything, anything)
        expect(worker).not_to receive(:process_user_mapping).with(user3, anything, anything)
        expect(Rails.logger).to receive(:info).with(/Auth created count/)
        expect(Rails.logger).to receive(:info).with(/Auth updated count/)
        expect(Rails.logger).to receive(:info).with(/freshid_uid updated count/)

        worker.send(:update_user_mapping, sandbox_account)
      end
    end

    describe '#process_user_mapping' do
      let(:user) { double('User', email: 'user@example.com') }
      let(:counters) { { auth_created: 0, auth_updated: 0, uid_updated: 0 } }

      it 'updates user mappings when freshid_user exists (covers lines 103-106)' do
        freshid_user = double('FreshidUser', id: 'uuid-123')
        allow(worker).to receive(:find_or_create_freshid_user).with(user, 'org-domain').and_return(freshid_user)
        expect(worker).to receive(:update_user_freshid_mappings).with(user, freshid_user, counters)

        worker.send(:process_user_mapping, user, 'org-domain', counters)
      end

      it 'returns early when freshid_user is blank (covers line 104)' do
        allow(worker).to receive(:find_or_create_freshid_user).with(user, 'org-domain').and_return(nil)
        expect(worker).not_to receive(:update_user_freshid_mappings)

        worker.send(:process_user_mapping, user, 'org-domain', counters)
      end
    end

    describe '#find_or_create_freshid_user' do
      let(:user) { double('User', email: 'user@example.com') }

      it 'finds existing user when already mapped (covers lines 111-112)' do
        allow(user).to receive(:send).with(:user_already_mapped_in_org?).and_return(true)
        freshid_user = double('FreshidUser')
        allow(Freshid::V2::Models::User).to receive(:find_by).with(email: 'user@example.com').and_return(freshid_user)

        result = worker.send(:find_or_create_freshid_user, user, 'org-domain')
        expect(result).to eq(freshid_user)
      end

      it 'creates new user when not mapped (covers lines 114)' do
        allow(user).to receive(:send).with(:user_already_mapped_in_org?).and_return(false)
        allow(user).to receive(:freshid_attributes).and_return({})
        freshid_user = double('FreshidUser')
        allow(Freshid::V2::Models::User).to receive(:create).with({}, 'org-domain').and_return(freshid_user)

        result = worker.send(:find_or_create_freshid_user, user, 'org-domain')
        expect(result).to eq(freshid_user)
      end

      it 'handles errors gracefully (covers lines 117-118)' do
        allow(user).to receive(:send).with(:user_already_mapped_in_org?).and_return(false)
        allow(user).to receive(:freshid_attributes).and_return({})
        allow(Freshid::V2::Models::User).to receive(:create).and_raise(StandardError.new('Test error'))
        expect(Rails.logger).to receive(:info).with(/Error in creating user/)

        result = worker.send(:find_or_create_freshid_user, user, 'org-domain')
        expect(result).to be_nil
      end
    end

    describe '#update_user_freshid_mappings' do
      let(:user) { double('User', email: 'user@example.com') }
      let(:freshid_user) { double('FreshidUser', id: 'uuid-123') }
      let(:counters) { { auth_created: 0, auth_updated: 0, uid_updated: 0 } }

      it 'updates authorization and user id (covers lines 122-124)' do
        expect(worker).to receive(:update_freshid_authorization).with(user, 'uuid-123', counters)
        expect(worker).to receive(:update_freshid_user_id).with(user, 'uuid-123', counters)

        worker.send(:update_user_freshid_mappings, user, freshid_user, counters)
      end
    end

    describe '#update_freshid_authorization' do
      let(:user) { double('User', email: 'user@example.com') }
      let(:counters) { { auth_created: 0, auth_updated: 0, uid_updated: 0 } }

      it 'creates authorization when blank (covers lines 129-132)' do
        allow(user).to receive(:freshid_authorization).and_return(nil)
        auth = double('FreshidAuthorization')
        expect(user).to receive(:create_freshid_authorization).with(uid: 'uuid-123').and_return(auth)

        worker.send(:update_freshid_authorization, user, 'uuid-123', counters)
        expect(counters[:auth_created]).to eq(1)
      end

      it 'executes line 132 by actually calling create_freshid_authorization (covers line 132)' do
        allow(user).to receive(:freshid_authorization).and_return(nil)
        auth = double('FreshidAuthorization')
        expect(user).to receive(:create_freshid_authorization).with(uid: 'uuid-123').and_return(auth)

        worker.send(:update_freshid_authorization, user, 'uuid-123', counters)
        expect(counters[:auth_created]).to eq(1)
      end

      it 'updates authorization when uid differs (covers lines 132-135)' do
        auth = double('FreshidAuthorization')
        allow(auth).to receive(:blank?).and_return(false)
        allow(auth).to receive(:uid).and_return('old-uuid-456')
        allow(user).to receive(:freshid_authorization).and_return(auth)
        expect(auth).to receive(:update_columns).with(uid: 'uuid-123')

        worker.send(:update_freshid_authorization, user, 'uuid-123', counters)

        expect(counters[:auth_updated]).to eq(1)
      end

      it 'executes line 132 elsif condition when uid matches freshid_uid (covers line 132 else branch)' do
        auth = double('FreshidAuthorization')
        allow(auth).to receive(:blank?).and_return(false)
        allow(auth).to receive(:uid).and_return('same-uid-123')
        allow(user).to receive(:freshid_authorization).and_return(auth)
        expect(auth).not_to receive(:uid=)
        expect(auth).not_to receive(:save!).with(validate: false)

        worker.send(:update_freshid_authorization, user, 'same-uid-123', counters)

        expect(counters[:auth_updated]).to eq(0)
        expect(counters[:auth_created]).to eq(0)
      end
    end

    describe '#update_freshid_user_id' do
      let(:user) { double('User', email: 'user@example.com', freshid_user_id: 'old-uuid') }
      let(:counters) { { auth_created: 0, auth_updated: 0, uid_updated: 0 } }

      it 'updates user id when different (covers lines 140-144)' do
        allow(user).to receive(:freshid_user_id=).with('uuid-123')
        expect(user).to receive(:update_columns).with(freshid_user_id: 'uuid-123')

        worker.send(:update_freshid_user_id, user, 'uuid-123', counters)
        expect(counters[:uid_updated]).to eq(1)
      end

      it 'returns early when user id matches (covers line 140)' do
        allow(user).to receive(:freshid_user_id).and_return('uuid-123')

        worker.send(:update_freshid_user_id, user, 'uuid-123', counters)
        expect(counters[:uid_updated]).to eq(0)
      end
    end

    describe '#log_user_mapping_results' do
      it 'logs all counter values (covers lines 148-150)' do
        counters = { auth_created: 5, auth_updated: 3, uid_updated: 2 }
        expect(Rails.logger).to receive(:info).with(/Auth created count 5/)
        expect(Rails.logger).to receive(:info).with(/Auth updated count 3/)
        expect(Rails.logger).to receive(:info).with(/freshid_uid updated count 2/)

        worker.send(:log_user_mapping_results, counters)
      end
    end

    describe '#clear_cache' do
      it 'clears and logs cache operations (covers lines 154-164)' do
        allow(MemcacheKeys).to receive(:key).with(:portal_by_url, 'test.freshservice.com').and_return('cache_key')
        allow(MemcacheKeys).to receive(:get_from_cache).with('cache_key').and_return('cache_data')
        allow(MemcacheKeys).to receive(:delete_from_cache).with('cache_key')
        allow(MemcacheKeys).to receive(:key).with(:account_main_portal, 123).and_return('main_portal_key')
        allow(MemcacheKeys).to receive(:delete_from_cache).with('main_portal_key')
        expect(Rails.logger).to receive(:info).with(/--- before updating cache/)
        expect(Rails.logger).to receive(:info).with(/cache_data/).twice
        expect(Rails.logger).to receive(:info).with(/--- after updating cache/)

        worker.send(:clear_cache, 123, 'test.freshservice.com')
      end
    end
  end
end
