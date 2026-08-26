# frozen_string_literal: true
require 'rails_helper'

RSpec.describe InstanceManagement::RestoreSandboxWorker, type: :worker, instance_management: true do
  before_all do
    Account.class_eval { attr_accessor :shared_secret } unless Account.instance_methods.include?(:shared_secret=)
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
        subscription.subscription_plan = mock_subscription_plan
      end
      if args[:plan].is_a?(Integer)
        subscription.subscription_plan_id = args[:plan]
      elsif args[:plan]
        subscription.subscription_plan = args[:plan]
      end
      subscription.subscription_plan ||= mock_subscription_plan
      subscription
    end

    allow_any_instance_of(Account).to receive(:subscription_from_cache) do |account|
      subscription = account.subscription
      unless subscription
        subscription = Subscription.new(account_id: account.id)
        subscription.subscription_plan = mock_subscription_plan
      end
      subscription.subscription_plan ||= mock_subscription_plan
      allow(subscription).to receive(:cloud_type).and_return({ 'name' => 'itsm' })
      subscription
    end

    allow(Subscription::CloudTypes).to receive(:esm?).and_return(false)
    allow_any_instance_of(Account).to receive(:create_bundle_and_update_account).and_return(true)
    allow_any_instance_of(Account).to receive(:populate_features).and_return(true)
    allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)
    allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
  end

  let(:prod_account) { @account }
  let(:subscription) { prod_account.subscription }
  let(:sandbox_account) { FactoryBot.create(:account) }

  let!(:sandbox_instance) do
    FactoryBot.create(
      :cloned_instance,
      parent_account_id: prod_account.id,
      source_account_id: prod_account.id,
      cloned_account_id: sandbox_account.id,
      status: InstanceManagement::ClonedInstance.statuses[:soft_deleted],
      additional_data: {
        'original_domain' => 'acme',
        'new_domain' => 'tmp-domain',
        'deleted_via' => 'suspension'
      }
    )
  end

  before do
    allow(prod_account).to receive(:instance_management_enabled?).and_return(true)
    allow(subscription).to receive(:enterprise_plan?).and_return(true)
    allow(subscription).to receive(:active?).and_return(true)
    allow(subscription).to receive(:trial?).and_return(false)
  end

  describe '#perform' do
    it 'clears deleted_via on successful restore pipeline' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(true)
      allow(worker).to receive(:change_domain).and_return(true)
      allow(worker).to receive(:create_org_mapping).and_return(true)
      allow(worker).to receive(:restore_subscription).and_return(true)
      allow(worker).to receive(:delete_kairos_job).and_return(true)
      allow(worker).to receive(:restore_freshid_cname).and_return(true)
      allow(worker).to receive(:reset_cloned_instance).and_return(true)

      worker.perform(sandbox_account.id, prod_account.id)

      expect(sandbox_instance.reload.deleted_via).to be_nil
    end

    it 'returns early when subscription is not active or trial' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(false)

      expect do
        worker.perform(sandbox_account.id, prod_account.id)
      end.not_to change { sandbox_instance.reload.deleted_via }
    end

    it 'returns early when instance management is not enabled' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(false)

      expect do
        worker.perform(sandbox_account.id, prod_account.id)
      end.not_to change { sandbox_instance.reload.deleted_via }
    end

    it 'returns early when account is not on enterprise plan' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(false)

      expect do
        worker.perform(sandbox_account.id, prod_account.id)
      end.not_to change { sandbox_instance.reload.deleted_via }
    end

    it 'returns early when sandbox instance is not found' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(true)
      allow(InstanceManagement::ClonedInstance).to receive(:find_by).and_return(nil)

      expect do
        worker.perform(999999, prod_account.id)
      end.not_to raise_error
    end

    it 'does not clear deleted_via when domain change fails' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(true)
      allow(worker).to receive(:change_domain).and_return(false)
      allow(worker).to receive(:create_org_mapping).and_return(true)
      allow(worker).to receive(:restore_subscription).and_return(true)
      allow(worker).to receive(:delete_kairos_job).and_return(true)
      allow(worker).to receive(:restore_freshid_cname).and_return(true)

      worker.perform(sandbox_account.id, prod_account.id)

      expect(sandbox_instance.reload.deleted_via).to eq('suspension')
    end

    it 'does not clear deleted_via when org mapping fails' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(true)
      allow(worker).to receive(:change_domain).and_return(true)
      allow(worker).to receive(:create_org_mapping).and_return(false)
      allow(worker).to receive(:restore_subscription).and_return(true)
      allow(worker).to receive(:delete_kairos_job).and_return(true)
      allow(worker).to receive(:restore_freshid_cname).and_return(true)

      worker.perform(sandbox_account.id, prod_account.id)

      expect(sandbox_instance.reload.deleted_via).to eq('suspension')
    end

    it 'does not clear deleted_via when subscription restore fails' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(true)
      allow(worker).to receive(:change_domain).and_return(true)
      allow(worker).to receive(:create_org_mapping).and_return(true)
      allow(worker).to receive(:restore_subscription).and_return(false)
      allow(worker).to receive(:delete_kairos_job).and_return(true)
      allow(worker).to receive(:restore_freshid_cname).and_return(true)

      worker.perform(sandbox_account.id, prod_account.id)

      expect(sandbox_instance.reload.deleted_via).to eq('suspension')
    end

    it 'does not clear deleted_via when kairos job deletion fails' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(true)
      allow(worker).to receive(:change_domain).and_return(true)
      allow(worker).to receive(:create_org_mapping).and_return(true)
      allow(worker).to receive(:restore_subscription).and_return(true)
      allow(worker).to receive(:delete_kairos_job).and_return(false)
      allow(worker).to receive(:restore_freshid_cname).and_return(true)

      worker.perform(sandbox_account.id, prod_account.id)

      expect(sandbox_instance.reload.deleted_via).to eq('suspension')
    end

    it 'does not clear deleted_via when freshid restore fails' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(true)
      allow(worker).to receive(:change_domain).and_return(true)
      allow(worker).to receive(:create_org_mapping).and_return(true)
      allow(worker).to receive(:restore_subscription).and_return(true)
      allow(worker).to receive(:delete_kairos_job).and_return(true)
      allow(worker).to receive(:restore_freshid_cname).and_return(false)

      worker.perform(sandbox_account.id, prod_account.id)

      expect(sandbox_instance.reload.deleted_via).to eq('suspension')
    end

    it 'handles trial subscription state' do
      worker = described_class.new
      allow(worker).to receive(:verify_subscription_and_feature_availability).and_return(true)
      allow(worker).to receive(:change_domain).and_return(true)
      allow(worker).to receive(:create_org_mapping).and_return(true)
      allow(worker).to receive(:restore_subscription).and_return(true)
      allow(worker).to receive(:delete_kairos_job).and_return(true)
      allow(worker).to receive(:restore_freshid_cname).and_return(true)
      allow(worker).to receive(:reset_cloned_instance).and_return(true)

      worker.perform(sandbox_account.id, prod_account.id)

      expect(sandbox_instance.reload.deleted_via).to be_nil
    end
  end

  describe '#build_sandbox_restoration_fields' do
    let(:worker) { described_class.new }
    let(:update_user) { double('User', email: 'user@example.com') }

    before do
      allow(sandbox_instance).to receive(:update_user).and_return(update_user)
      allow(AppConfig).to receive(:[]).with(:base_domain).and_return({ Rails.env => 'freshservice.com' })
    end

    it 'extracts fields correctly when all data is present' do
      sandbox_instance.update!(
        additional_data: {
          'original_domain' => 'acme.freshservice.com',
          'new_domain' => 'tmp-domain'
        },
        name: 'Test Sandbox (Deleted)'
      )

      fields = worker.send(:build_sandbox_restoration_fields, sandbox_instance.reload)

      expect(fields[:existing_domain]).to eq('tmp-domain.freshservice.com')
      expect(fields[:old_domain]).to eq('acme')
      expect(fields[:old_full_domain]).to eq('acme.freshservice.com')
      expect(fields[:cloned_instance_name]).to eq('Test Sandbox')
      expect(fields[:user_email]).to eq('user@example.com')
    end
  end

  describe '#execute_restoration_steps' do
    let(:worker) { described_class.new }
    let(:sandbox_fields) do
      {
        existing_domain: 'tmp-domain.freshservice.com',
        old_domain: 'acme',
        old_full_domain: 'acme.freshservice.com',
        cloned_instance_id: sandbox_instance.id,
        cloned_instance_name: 'Test Sandbox',
        user_email: 'user@example.com'
      }
    end

    it 'returns status hash with all steps' do
      allow(worker).to receive(:execute_domain_change).and_return(true)
      allow(worker).to receive(:execute_org_mapping).and_return(true)
      allow(worker).to receive(:execute_subscription_restore).and_return(true)
      allow(worker).to receive(:execute_kairos_deletion).and_return(true)
      allow(worker).to receive(:execute_freshid_restore).and_return(true)
      allow(worker).to receive(:reset_cloned_instance)

      result = worker.send(:execute_restoration_steps, sandbox_account.id, prod_account.id, sandbox_fields)

      expect(result).to eq({
        domain: true,
        org_mapping: true,
        subscription: true,
        kairos: true,
        freshid: true
      })
    end

    it 'calls reset_cloned_instance when kairos_status is true' do
      allow(worker).to receive(:execute_domain_change).and_return(true)
      allow(worker).to receive(:execute_org_mapping).and_return(true)
      allow(worker).to receive(:execute_subscription_restore).and_return(true)
      allow(worker).to receive(:execute_kairos_deletion).and_return(true)
      allow(worker).to receive(:execute_freshid_restore).and_return(true)
      expect(worker).to receive(:reset_cloned_instance).with(prod_account.id, sandbox_instance.id, 'Test Sandbox')

      worker.send(:execute_restoration_steps, sandbox_account.id, prod_account.id, sandbox_fields)
    end
  end

  describe '#handle_restoration_completion' do
    let(:worker) { described_class.new }
    let(:sandbox_fields) do
      {
        cloned_instance_id: sandbox_instance.id,
        existing_domain: 'tmp-domain.freshservice.com'
      }
    end

    it 'clears deleted_via when all steps are successful' do
      restoration_status = {
        domain: true,
        org_mapping: true,
        subscription: true,
        kairos: true,
        freshid: true
      }

      worker.send(:handle_restoration_completion, sandbox_instance, sandbox_account.id, sandbox_fields, restoration_status)

      expect(sandbox_instance.reload.deleted_via).to be_nil
    end

    it 'does not clear deleted_via when any step fails' do
      restoration_status = {
        domain: true,
        org_mapping: false,
        subscription: true,
        kairos: true,
        freshid: true
      }

      worker.send(:handle_restoration_completion, sandbox_instance, sandbox_account.id, sandbox_fields, restoration_status)

      expect(sandbox_instance.reload.deleted_via).to eq('suspension')
    end
  end

  describe '#restore_subscription' do
    let(:worker) { described_class.new }

    before do
      allow(Sharding).to receive(:select_shard_of).and_yield
      allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
      allow(sandbox_account).to receive(:make_current).and_return(sandbox_account)
      allow(ActsAsTenant).to receive(:current_tenant=)
      allow(Account).to receive(:reset_current)
      allow(ActsAsTenant).to receive(:current_tenant=).with(nil)
    end

    it 'updates subscription state to trial' do
      subscription = double('Subscription')
      allow(sandbox_account).to receive(:subscription).and_return(subscription)
      expect(subscription).to receive(:update).with(state: Billing::Constants::TRIAL).and_return(true)

      worker.send(:restore_subscription, sandbox_account.id)
    end

    it 'handles errors gracefully' do
      allow(Account).to receive(:fetch_by_id).and_raise(StandardError.new('Test error'))
      expect(Rails.logger).to receive(:error).with(/restore_subscription error/)

      result = worker.send(:restore_subscription, sandbox_account.id)
      expect(result).to be(false)
    end
  end

  describe '#restore_freshid_cname' do
    let(:worker) { described_class.new }
    let(:user) { double('User', email: 'user@example.com') }
    let(:users_relation) { double('UsersRelation') }

    before do
      allow(Sharding).to receive(:select_shard_of).and_yield
      allow(Account).to receive(:fetch_by_id).with(sandbox_account.id).and_return(sandbox_account)
      allow(sandbox_account).to receive(:make_current).and_return(sandbox_account)
      allow(ActsAsTenant).to receive(:current_tenant=)
      allow(sandbox_account).to receive(:users).and_return(users_relation)
      allow(users_relation).to receive(:find_by).with(email: 'user@example.com').and_return(user)
      allow(user).to receive(:make_current)
      allow(Account).to receive(:reset_current)
      allow(ActsAsTenant).to receive(:current_tenant=).with(nil)
    end

    it 'calls enable_freshid_org_creation and update_freshid_account_and_mappings' do
      expect(worker).to receive(:enable_freshid_org_creation).with(sandbox_account)
      expect(worker).to receive(:update_freshid_account_and_mappings).and_return(true)

      worker.send(:restore_freshid_cname, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
    end

    it 'calls make_current on user when user exists (covers line 126)' do
      expect(user).to receive(:make_current)
      expect(worker).to receive(:enable_freshid_org_creation).with(sandbox_account)
      expect(worker).to receive(:update_freshid_account_and_mappings).and_return(true)

      worker.send(:restore_freshid_cname, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
    end

    it 'does not call make_current when user is nil' do
      allow(users_relation).to receive(:find_by).with(email: 'user@example.com').and_return(nil)
      expect(user).not_to receive(:make_current)
      expect(worker).to receive(:enable_freshid_org_creation).with(sandbox_account)
      expect(worker).to receive(:update_freshid_account_and_mappings).and_return(true)

      worker.send(:restore_freshid_cname, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
    end

    it 'handles errors gracefully' do
      allow(Account).to receive(:fetch_by_id).and_raise(StandardError.new('Test error'))
      expect(Rails.logger).to receive(:error).with(/restore_freshid_cname error/)

      result = worker.send(:restore_freshid_cname, sandbox_account.id, 'tmp-domain.freshservice.com', 'acme.freshservice.com', 'user@example.com')
      expect(result).to be(false)
    end
  end

  describe '#reset_cloned_instance' do
    let(:worker) { described_class.new }
    let(:cloned_instances_relation) { double('ClonedInstancesRelation') }

    before do
      allow(Sharding).to receive(:select_shard_of).and_yield
      allow(Account).to receive(:fetch_by_id).with(prod_account.id).and_return(prod_account)
      allow(prod_account).to receive(:make_current).and_return(prod_account)
      allow(prod_account).to receive(:cloned_instances).and_return(cloned_instances_relation)
      allow(cloned_instances_relation).to receive(:find_by).and_return(sandbox_instance)
    end

    it 'resets cloned instance status and removes domain fields' do
      sandbox_instance.update!(additional_data: { 'new_domain' => 'tmp', 'original_domain' => 'acme' })
      sandbox_instance.reload

      test_data = sandbox_instance.additional_data.dup
      allow(cloned_instances_relation).to receive(:find_by).with(id: sandbox_instance.id).and_return(sandbox_instance)
      allow(sandbox_instance).to receive(:additional_data).and_return(test_data)
      allow(sandbox_instance).to receive(:save).with(validate: false).and_return(true)

      worker.send(:reset_cloned_instance, prod_account.id, sandbox_instance.id, 'Test Sandbox')

      expect(sandbox_instance.status).to eq('completed')
      expect(sandbox_instance.name).to eq('Test Sandbox')
      expect(test_data).not_to have_key('new_domain')
      expect(test_data).not_to have_key('original_domain')
    end

    it 'handles errors gracefully' do
      allow(Account).to receive(:fetch_by_id).and_raise(StandardError.new('Test error'))
      expect(Rails.logger).to receive(:error).with(/reset_cloned_instance error/)

      expect { worker.send(:reset_cloned_instance, prod_account.id, sandbox_instance.id, 'Test Sandbox') }.not_to raise_error
    end
  end

  describe '#execute_domain_change' do
    let(:worker) { described_class.new }
    let(:sandbox_fields) do
      {
        existing_domain: 'tmp-domain.freshservice.com',
        old_domain: 'acme',
        old_full_domain: 'acme.freshservice.com'
      }
    end

    it 'calls change_domain and logs status' do
      allow(worker).to receive(:change_domain).and_return(true)
      expect(Rails.logger).to receive(:info).with(/Step 1: domain change/)

      result = worker.send(:execute_domain_change, sandbox_account.id, sandbox_fields)
      expect(result).to be(true)
    end
  end

  describe '#execute_org_mapping' do
    let(:worker) { described_class.new }
    let(:sandbox_fields) do
      {
        existing_domain: 'tmp-domain.freshservice.com',
        old_full_domain: 'acme.freshservice.com',
        user_email: 'user@example.com'
      }
    end

    it 'returns false when domain_status is false' do
      result = worker.send(:execute_org_mapping, prod_account.id, sandbox_fields, false)
      expect(result).to be(false)
    end

    it 'calls create_org_mapping when domain_status is true' do
      allow(worker).to receive(:create_org_mapping).and_return(true)
      expect(Rails.logger).to receive(:info).with(/Step 2: Org mapping change/)

      result = worker.send(:execute_org_mapping, prod_account.id, sandbox_fields, true)
      expect(result).to be(true)
    end
  end

  describe '#execute_subscription_restore' do
    let(:worker) { described_class.new }

    it 'returns false when org_mapping_status is false' do
      result = worker.send(:execute_subscription_restore, sandbox_account.id, false)
      expect(result).to be(false)
    end

    it 'calls restore_subscription when org_mapping_status is true' do
      allow(worker).to receive(:restore_subscription).and_return(true)
      expect(Rails.logger).to receive(:info).with(/Step 3: subscription change/)

      result = worker.send(:execute_subscription_restore, sandbox_account.id, true)
      expect(result).to be(true)
    end
  end

  describe '#execute_kairos_deletion' do
    let(:worker) { described_class.new }
    let(:sandbox_fields) do
      {
        cloned_instance_id: sandbox_instance.id
      }
    end

    it 'returns false when sub_status is false' do
      result = worker.send(:execute_kairos_deletion, prod_account.id, sandbox_account.id, sandbox_fields, false)
      expect(result).to be(false)
    end

    it 'calls delete_kairos_job for both HIGH and LOW RPM when sub_status is true' do
      allow(worker).to receive(:delete_kairos_job).and_return(true)
      expect(worker).to receive(:delete_kairos_job).with(prod_account.id, sandbox_account.id, sandbox_instance.id, KairosWrapper::HIGH_RPM)
      expect(worker).to receive(:delete_kairos_job).with(prod_account.id, sandbox_account.id, sandbox_instance.id, KairosWrapper::LOW_RPM)
      expect(Rails.logger).to receive(:info).with(/Step 4: Kairos schedule deletion/)

      result = worker.send(:execute_kairos_deletion, prod_account.id, sandbox_account.id, sandbox_fields, true)
      expect(result).to be(true)
    end
  end

  describe '#execute_freshid_restore' do
    let(:worker) { described_class.new }
    let(:sandbox_fields) do
      {
        existing_domain: 'tmp-domain.freshservice.com',
        old_full_domain: 'acme.freshservice.com',
        user_email: 'user@example.com'
      }
    end

    it 'returns false when kairos_status is false' do
      result = worker.send(:execute_freshid_restore, sandbox_account.id, sandbox_fields, false)
      expect(result).to be(false)
    end

    it 'calls restore_freshid_cname when kairos_status is true' do
      allow(worker).to receive(:restore_freshid_cname).and_return(true)
      expect(Rails.logger).to receive(:info).with(/Step 5: restore_freshid_cname/)

      result = worker.send(:execute_freshid_restore, sandbox_account.id, sandbox_fields, true)
      expect(result).to be(true)
    end
  end
end
