# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/billing/spec/support/ubx_events_helper.rb')

describe Subscription do
  include UbxEventsHelper

  let!(:asset_pack) { Itil::AssetPlan.where(name: '500 Packet V3') }

  context 'after_commit :push_to_ubx on create (subscription.rb line 128)' do
    let(:push_to_ubx_callback) do
      Subscription._commit_callbacks.find { |c| c.filter == :push_to_ubx }
    end

    let(:push_to_ubx_if_proc) do
      expect(push_to_ubx_callback).to be_present
      raw_if = push_to_ubx_callback.instance_variable_get(:@if)
      expect(raw_if).to be_present
      # Rails 7+ stores :if as an Array of filters; a single `if: Proc.new { ... }` is `[#<Proc>]`.
      # With `on: :create`, rails6_patches prepends `-> { transaction_include_any_action?(...) }`
      # (0-arity lambda) before the model proc — use .last for the Subscription condition.
      condition = raw_if.is_a?(Proc) ? raw_if : raw_if.grep(Proc).last
      expect(condition).to be_a(Proc)
      condition
    end

    let(:subscription_record) { @account.subscription }

    around do |example|
      previous_aloha = RequestStore.store[:aloha_signup]
      example.run
    ensure
      if previous_aloha.nil?
        RequestStore.store.delete(:aloha_signup)
      else
        RequestStore.store[:aloha_signup] = previous_aloha
      end
    end

    context 'when ubx_enabled_for_signup? is false' do
      before do
        allow_any_instance_of(Account).to receive(:ubx_enabled_for_signup?).and_return(false)
      end

      it 'does not satisfy the callback condition (short-circuits before aloha checks)' do
        expect(push_to_ubx_if_proc.call(subscription_record)).to eq(false)
      end
    end

    context 'when ubx_enabled_for_signup? is true' do
      before do
        allow_any_instance_of(Account).to receive(:ubx_enabled_for_signup?).and_return(true)
      end

      # subscription.rb: `if: -> { ... ubx_enabled_for_signup? && !aloha_signup? }`
      it 'satisfies the callback condition when not in aloha signup flow' do
        RequestStore.store.delete(:aloha_signup)
        expect(push_to_ubx_if_proc.call(subscription_record)).to eq(true)
      end

      it 'does not satisfy the callback condition when RequestStore[:aloha_signup] is set (aloha_signup?)' do
        RequestStore.store[:aloha_signup] = true
        expect(push_to_ubx_if_proc.call(subscription_record)).to eq(false)
      end
    end
  end

  context 'Ubx Subscription Id' do
    it 'should update ubx_subscription_id' do
      subscription = @account.subscription
      subscription.ubx_subscription_id = @account.id
      expect(subscription.save).to eq(true)
    end
  end

  context 'ADDITIONAL_INFO_ATTRIBUTES' do
    let(:subscription) { @account.subscription }

    it 'includes sandbox_addon_max_limit in ADDITIONAL_INFO_ATTRIBUTES' do
      expect(Subscription::ADDITIONAL_INFO_ATTRIBUTES).to include(:sandbox_addon_max_limit)
    end

    it 'includes max_cloned_instances_limit in ADDITIONAL_INFO_ATTRIBUTES' do
      expect(Subscription::ADDITIONAL_INFO_ATTRIBUTES).to include(:max_cloned_instances_limit)
    end

    it 'allows setting sandbox_addon_max_limit via additional_info' do
      subscription.sandbox_addon_max_limit = 5
      subscription.save!
      expect(subscription.reload.sandbox_addon_max_limit).to eq(5)
    end

    it 'allows setting max_cloned_instances_limit via additional_info' do
      subscription.max_cloned_instances_limit = 10
      subscription.save!
      expect(subscription.reload.max_cloned_instances_limit).to eq(10)
    end

    it 'persists sandbox_addon_max_limit as nil when not set' do
      subscription.sandbox_addon_max_limit = nil
      subscription.save!
      expect(subscription.reload.sandbox_addon_max_limit).to be_nil
    end

    it 'persists max_cloned_instances_limit as nil when not set' do
      subscription.max_cloned_instances_limit = nil
      subscription.save!
      expect(subscription.reload.max_cloned_instances_limit).to be_nil
    end

    it 'allows updating sandbox_addon_max_limit multiple times' do
      subscription.sandbox_addon_max_limit = 5
      subscription.save!
      expect(subscription.reload.sandbox_addon_max_limit).to eq(5)

      subscription.sandbox_addon_max_limit = 10
      subscription.save!
      expect(subscription.reload.sandbox_addon_max_limit).to eq(10)
    end

    it 'allows updating max_cloned_instances_limit multiple times' do
      subscription.max_cloned_instances_limit = 3
      subscription.save!
      expect(subscription.reload.max_cloned_instances_limit).to eq(3)

      subscription.max_cloned_instances_limit = 6
      subscription.save!
      expect(subscription.reload.max_cloned_instances_limit).to eq(6)
    end

    it 'handles zero values for sandbox_addon_max_limit' do
      subscription.sandbox_addon_max_limit = 0
      subscription.save!
      expect(subscription.reload.sandbox_addon_max_limit).to eq(0)
    end

    it 'handles zero values for max_cloned_instances_limit' do
      subscription.max_cloned_instances_limit = 0
      subscription.save!
      expect(subscription.reload.max_cloned_instances_limit).to eq(0)
    end

    it 'allows setting both attributes independently' do
      subscription.sandbox_addon_max_limit = 5
      subscription.max_cloned_instances_limit = 10
      subscription.save!

      subscription.reload
      expect(subscription.sandbox_addon_max_limit).to eq(5)
      expect(subscription.max_cloned_instances_limit).to eq(10)
    end

    it 'does not affect other ADDITIONAL_INFO_ATTRIBUTES when setting new attributes' do
      subscription.customer_id = 'test_customer_123'
      subscription.sandbox_addon_max_limit = 5
      subscription.save!

      subscription.reload
      expect(subscription.customer_id).to eq('test_customer_123')
      expect(subscription.sandbox_addon_max_limit).to eq(5)
    end

    it 'handles large values for sandbox_addon_max_limit' do
      subscription.sandbox_addon_max_limit = 1000
      subscription.save!
      expect(subscription.reload.sandbox_addon_max_limit).to eq(1000)
    end

    it 'handles large values for max_cloned_instances_limit' do
      subscription.max_cloned_instances_limit = 100
      subscription.save!
      expect(subscription.reload.max_cloned_instances_limit).to eq(100)
    end
  end

  context 'Push central data with routing key' do
    it 'should send data to central on subscription update' do
      subscription = @account.subscription
      Sidekiq::Worker.clear_all
      subscription.update(agent_limit: rand(1..99))
      expect(Sidekiq::Queues.jobs_by_worker['FreshPipe'].count).to eq(2)
    end

    it 'should not send data to central on subscription update on non audit values' do
      subscription = @account.subscription
      Sidekiq::Worker.clear_all
      subscription.update(free_agents: rand(1..99))
      expect(Sidekiq::Queues.jobs_by_worker['FreshPipe'].count).to eq(0)
    end

    it 'does not push when @central_changes is blank and addons_changed is false' do
      subscription = @account.subscription 
      subscription.instance_variable_set(:@central_changes, nil)
      subscription.addons_changed = false
      expect(LoadBalancedSidekiqWorker).not_to receive(:enqueue).with(FreshPipe, anything)
      expect(GlobalSidekiqWorker).not_to receive(:enqueue).with(FreshPipe, anything)
      subscription.send(:push_to_central_v2)
    end

    it 'pushes when @central_changes is present (even with addons_changed false)' do
      subscription = @account.subscription
      previous_count = Sidekiq::Queues.jobs_by_worker['FreshPipe'].count
      subscription.update(agent_limit: rand(1..99))
      expect(Sidekiq::Queues.jobs_by_worker['FreshPipe'].count).to eq(previous_count + 2)
    end

    it 'pushes when @central_changes is blank but addons_changed is true' do
      subscription = @account.subscription
      subscription.instance_variable_set(:@central_changes, nil)
      subscription.addons_changed = true
      previous_count = Sidekiq::Queues.jobs_by_worker['FreshPipe'].count
      subscription.send(:push_to_central_v2)
      expect(Sidekiq::Queues.jobs_by_worker['FreshPipe'].count).to eq(previous_count + 1)
    end
  end

  context 'Set billing params and cloud type as expected' do
    it 'should not update if same currency name given' do
      subscription = @account.subscription
      currency_name = subscription.currency.name
      subscription.set_billing_params(currency_name)
      expect(subscription.currency.name).to eql(currency_name)
    end

    it 'should update if different currency name given' do
      subscription = @account.subscription
      currency = Subscription::Currency.find_by(name: 'INR')
      subscription.set_billing_params(currency.name)
      expect(subscription.currency.name).to eql(currency.name)
    end

    it 'should create cloud type with name if nil' do
      subscription = @account.subscription
      subscription.cloud_type = nil
      subscription.set_cloud_type('ESM', nil)
      expect(subscription.cloud_type).to eql({ 'name': 'ESM' })
    end

    it 'should set contract end date if the date is passed' do
      subscription = @account.subscription
      date_milli = Time.zone.now.to_i
      subscription.set_contract_end_date(date_milli)
      expect(subscription.contract_end_date).to eql(Time.at(date_milli).to_datetime.utc)
    end

    it 'should set contract end date as nil if the milliseconds is passed as nil' do
      subscription = @account.subscription
      subscription.set_contract_end_date(nil)
      expect(subscription.contract_end_date).to be_nil
    end

    it 'should set cloud type name and template type' do
      subscription = @account.subscription
      subscription.set_cloud_type('ESM', Workspace::TEMPLATE_TYPE[:hr])
      expect(subscription.cloud_type).to eql({ 'name': 'ESM', 'template_type_id': Workspace::TEMPLATE_TYPE[:hr] })
    end

    it 'should set cloud type name and template type should not be altered' do
      subscription = @account.subscription
      template_type_id = Workspace::TEMPLATE_TYPE[:hr]
      subscription.set_cloud_type('ESM', template_type_id)
      subscription.set_cloud_type('ESM', nil)
      expect(subscription.cloud_type).to eql({ 'name': 'ESM', 'template_type_id': template_type_id })
    end

    it 'should set cloud type name and template type should not be altered' do
      subscription = @account.subscription
      template_type_id = Workspace::TEMPLATE_TYPE[:hr]
      subscription.set_cloud_type('ESM', template_type_id)
      subscription.set_cloud_type('ESM', nil)
      expect(subscription.cloud_type).to eql({ name: 'ESM', template_type_id: template_type_id })
    end

    it 'should return nil when downgrade with business agent addon ' do
      allow_any_instance_of(Account).to receive(:subscription_change_config).and_return({cloud_change_helper: {esm_to_itsm: true, business_agents: 10, quantity: nil}})
      expect(@account.downgrade_with_business_agent_addon?).to eq(nil)
    end
  end

  context 'save(validate: false) and clear_cache' do
    it 'should update subscription without callbacks' do
      subscription = @account.subscription
      subscription.plan_id = 1
      subscription.agent_limit = 10
      subscription.sneaky_save_and_clear_cache
      assert @account.reload.subscription.plan_id == 1
      assert @account.subscription.agent_limit = 10
    end
  end

  it 'should return customers count and curreny details and plans' do
      subscription = @account.subscription
      subscription.plan_id = 1
      subscription.agent_limit = 10
      SubscriptionPlan.new.revenues
      expect(Subscription.monthly_revenue).to eq(0)
      expect(Subscription.customer_count).to eq(0)
      expect(Subscription.free_customers).to eq(0)
      expect(Subscription.paid_agent_count).to eq(0)
      expect(Subscription.fetch_monthly_revenue(Subscription::Currency.first)).to eq(0)
      expect(Subscription.free_agent_count).to eq(0)
      expect(Subscription.paid_agent_count).to eq(0)
      expect(Subscription.paid_agent_count).to eq(0)
      expect(Subscription.itil_free_agent_count).to eq(0)
      expect(subscription.cmrr_in_local_currency).to eq(119.0)
      expect(SubscriptionPlan.first.free_plan?).to eq(false)
      expect(subscription.added_addons).to eq([])
      expect(subscription.removed_addons).to eq([])
      expect(subscription.renewal_in?(123455)).to eq(false)
      expect(subscription.send(:free_plan?)).to eq(false)
    end

  context 'redirect to billing_site using ubx_vendor_id_from_cache' do
    before_all do
      @site = Billing::UBX_CONFIG['subscription_currencies'].invert[@account.currency_name]
    end

    it 'cache should return ubx_vendor_id' do
      @account.clear_ubx_vendor_id_from_cache
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      vendor_id = Faker::Number.number(digits: 18)
      stub_ubx_call(200, {'vendor_id': vendor_id})
      ubx_vendor_id = @account.ubx_vendor_id_from_cache
      expect(ubx_vendor_id).to eq(vendor_id)
      expect(@account.subscription.billing_site).to eq("https://#{@site}.chargebee.com/admin-console/subscriptions/#{ubx_vendor_id}")
      # this can be enabled once memcached runs in jenkins
      # cache_value = MemcacheKeys.get_from_cache(MemcacheKeys.key(:ubx_vendor_id, @account.id))
      # expect(cache_value).to eq(vendor_id)
    end

    it 'cache should redirct to prod billing site' do
      @account.clear_ubx_vendor_id_from_cache
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      vendor_id = Faker::Number.number(digits: 18)
      allow(Rails.env).to receive(:production?).and_return true
      allow_any_instance_of(Account).to receive(:unified_billing_enabled?).and_return true
      stub_ubx_call(200, {'vendor_id': vendor_id})
      ubx_vendor_id = @account.ubx_vendor_id_from_cache
      expect(ubx_vendor_id).to eq(vendor_id)
      expect(@account.subscription.billing_site).to eq("https://freshworks.chargebee.com/admin-console/subscriptions/#{ubx_vendor_id}")
    end

    it 'cache should return NullObject if ubx_subscription_id is nil' do
      @account.clear_ubx_vendor_id_from_cache
      ubx_subscription_id = nil
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      ubx_vendor_id = @account.ubx_vendor_id_from_cache
      expect(ubx_vendor_id).to eq(nil)
      @account.subscription.remove_instance_variable(:@billing_url) if @account.subscription.instance_variable_defined?(:@billing_url)
      expect(@account.subscription.billing_site).to eq("https://#{@site}.chargebee.com/admin-console/subscriptions/#{ubx_vendor_id}")
      # this can be enabled once memcached runs in jenkins
      # cache_value = MemcacheKeys.get_from_cache(MemcacheKeys.key(:ubx_vendor_id, @account.id))
      # expect(cache_value.class).to eq(NullObject)
    end

    it 'shoud return format_amount for EUR currency' do
      expect(@account.subscription.format_amount('109', 'EUR')).to eq('€109')
    end

    it 'shoud return currency unit' do
      allow_any_instance_of(Subscription).to receive(:current_account).and_return(@account)
      expect(@account.subscription.fetch_currency_unit).to eq('$')
    end

    it 'shoud return saas addon' do
      expect(@account.subscription.saas_addon).to eql({id: 'saas_management', quantity: nil})
    end

    it 'shoud return chargebee plan' do
      expect(@account.chargebee_plan).to eql('enterprise_monthly')
    end

    it 'set credit given' do
      @account.subscription.set_credits_given
      expect(@account.subscription.reload.credits_given).to eq(true)
    end

    it 'check invalid requester pm license limit' do
      allow_any_instance_of(Subscription).to receive(:requester_pm_total_licenses).and_return(-2)
      expect(@account.subscription.send(:check_requester_pm_license_limit).type).to match(/Your freshservice account currently has 0 Project-only/)
    end

    it 'check valid requester pm license limit' do
      allow_any_instance_of(Subscription).to receive(:requester_pm_total_licenses).and_return(2)
      expect(@account.subscription.send(:check_requester_pm_license_limit)).to eq(nil)
    end

    it 'cache should return nil if exception occurs in ubx' do
      @account.clear_ubx_vendor_id_from_cache
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      exception = Exception.new()
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_raise(exception)
      ubx_vendor_id = @account.ubx_vendor_id_from_cache
      expect(ubx_vendor_id).to eq(nil)
      @account.subscription.remove_instance_variable(:@billing_url) if @account.subscription.instance_variable_defined?(:@billing_url)
      expect(@account.subscription.billing_site).to eq("https://#{@site}.chargebee.com/admin-console/subscriptions/#{ubx_vendor_id}")
      # this can be enabled once memcached runs in jenkins
      # cache_value = MemcacheKeys.get_from_cache(MemcacheKeys.key(:ubx_vendor_id, @account.id))
      # expect(cache_value).to eq(nil)
    end

    it 'Trial days count should be modified as per the redis key' do
      current_time = Time.now.in_time_zone
      no_of_days = 14
      freeze_time(current_time) do
        BaseRedis.set_key(Redis::RedisKeys::PRODUCT_TRIAL_DAYS, no_of_days)
        MemoizeUntil.clear_now_for(:hour, :no_of_trial_days)
        calculated_time = (current_time.utc + Subscription.no_of_trial_days.days).to_i
        expect(Subscription.product_trial_days).to eq(calculated_time)
        expect(Subscription.no_of_trial_days).to eq(no_of_days)
      end
    end

    it 'Trial days count should fallback to 14 if redis key is not set' do
      current_time = Time.now.in_time_zone
      freeze_time(current_time) do
        BaseRedis.remove_key(Redis::RedisKeys::PRODUCT_TRIAL_DAYS)
        MemoizeUntil.clear_now_for(:hour, :no_of_trial_days)
        calculated_time = (current_time.utc + Subscription.no_of_trial_days.days).to_i
        expect(Subscription.product_trial_days).to eq(calculated_time)
        expect(Subscription.no_of_trial_days).to eq(Billing::Constants::DEFAULT_TRIAL_DAYS)
      end
    end

    it 'Trial days count is n days + m mins, should add 1 day' do
      current_time = Time.now.in_time_zone
      freeze_time(current_time) do
        no_of_trial_days = Billing::Constants::DEFAULT_TRIAL_DAYS
        allow_any_instance_of(Subscription).to receive(:next_renewal_at).and_return(current_time + no_of_trial_days.day + 2.minutes)
        expect(@account.subscription.trial_days).to eq(no_of_trial_days + 1)
      end
    end

    it 'Trial days count is n days - m mins, should not reduce 1 day' do
      current_time = Time.now.in_time_zone
      freeze_time(current_time) do
        no_of_trial_days = Billing::Constants::DEFAULT_TRIAL_DAYS
        allow_any_instance_of(Subscription).to receive(:next_renewal_at).and_return(current_time + no_of_trial_days.day - 2.minutes)
        expect(@account.subscription.trial_days).to eq(no_of_trial_days)
      end
    end

    it 'Should fallback to 0 if next_renewal_at is nil' do
      current_time = Time.now.in_time_zone
      freeze_time(current_time) do
        allow_any_instance_of(Subscription).to receive(:next_renewal_at).and_return(nil)
        expect(@account.subscription.trial_days).to eq(0)
      end
    end

    private

    TIME_ZONE = 'Chennai'

    def freeze_time(time)
      Time.zone = TIME_ZONE
      Timecop.freeze(time)
      yield
      Timecop.return
      Time.zone = TIME_ZONE
    end
  end

  context 'when suspended' do
    before_all do
      @account.subscription.update(state: Subscription::TRIAL)
      @account.subscription.reload
    end

    it 'should update cancelled_at for state changed from trial' do
      @account.subscription.state = Subscription::SUSPENDED
      @account.subscription.save!
      expect(@account.subscription.reload.cancelled_at).not_to be_nil
    end
  end

  context 'when reactivated' do
    before(:each) do
      @account.subscription.update(state: Subscription::SUSPENDED, amount: 1300)
      @account.subscription.reload
    end

    it 'should clear cancelled_at for state changed from suspended' do
      expect(@account.subscription.reload.cancelled_at).not_to be_nil
      @account.subscription.state = Subscription::TRIAL
      @account.subscription.save!
      expect(@account.subscription.reload.cancelled_at).to be_nil
    end
  end

  context 'instance management sandbox lifecycle' do
    let(:subscription) { @account.subscription }

    before do
      allow(@account).to receive(:instance_management_enabled?).and_return(true)
      allow(@account).to receive(:current_instance).and_return(double(production?: true))
      Sidekiq::Worker.clear_all
    end

    context 'on suspension' do
      it 'enqueues UpdateClonedInstances soft_delete with suspension reason when state changes to suspended' do
        # Ensure subscription starts in a different state
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub the entire ActiveRecord chain: cloned_instances.where.not(...).where.not(...).any?
        final_relation = double('FinalRelation', any?: true)
        where_chain2 = double('WhereChain2')
        where_not_cloned_relation = double('WhereNotClonedRelation')
        where_chain1 = double('WhereChain1')
        cloned_instances_relation = double('ClonedInstancesRelation')

        # Stub on subscription.account (not @account) since that's what the callback uses
        allow(subscription).to receive(:account).and_return(@account)
        allow(@account).to receive(:cloned_instances).and_return(cloned_instances_relation)
        # Stub where.not correctly: where(no_args) returns WhereChain, then not(...) is called
        allow(cloned_instances_relation).to receive(:where).with(no_args).and_return(where_chain1)
        allow(where_chain1).to receive(:not).with(cloned_account_id: @account.id).and_return(where_not_cloned_relation)
        allow(where_not_cloned_relation).to receive(:where).with(no_args).and_return(where_chain2)
        allow(where_chain2).to receive(:not).with(status: [InstanceManagement::ClonedInstance.statuses[:trashed], InstanceManagement::ClonedInstance.statuses[:soft_deleted], InstanceManagement::ClonedInstance.statuses[:detached]]).and_return(final_relation)

        subscription.update!(state: Subscription::SUSPENDED)

        jobs = Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances']
        expect(jobs.count).to eq(1)
        job = jobs.first
        args = job['args'].first
        # SidekiqWorker.enqueue moves account_id to top-level job hash, not in params
        expect(args['action'] || args[:action]).to eq('soft_delete')
        expect(job['account_id']).to eq(@account.id)
        expect(args['deleted_via'] || args[:deleted_via]).to eq('suspension')
      end

      it 'covers line 710 by executing full condition chain when all conditions pass' do
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub validations to prevent errors during cloned_instance creation
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
        allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)

        # Create a real cloned instance to ensure the .any? call is executed
        cloned_account_id = Faker::Number.number(digits: 4).to_i
        FactoryBot.create(:cloned_instance,
                          parent_account_id: @account.id,
                          source_account_id: @account.id,
                          cloned_account_id: cloned_account_id,
                          status: InstanceManagement::ClonedInstance.statuses[:completed])

        # Ensure all conditions on line 710 pass
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        allow(@account).to receive(:current_instance).and_return(double(production?: true))
        allow(subscription).to receive(:account).and_return(@account)

        subscription.update!(state: Subscription::SUSPENDED)

        jobs = Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances']
        expect(jobs.count).to eq(1)
      end

      it 'does not enqueue soft_delete when state does not change' do
        subscription.state = Subscription::SUSPENDED
        subscription.save!
        Sidekiq::Worker.clear_all

        # no state change on save
        subscription.update!(amount: subscription.amount + 100)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'does not enqueue soft_delete when instance management is disabled' do
        allow(@account).to receive(:instance_management_enabled?).and_return(false)

        subscription.update!(state: Subscription::SUSPENDED)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'executes line 710 return statement when cloned_instances query returns false (covers line 710)' do
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub the entire ActiveRecord chain to return false for .any?
        final_relation = double('FinalRelation', any?: false)
        where_chain2 = double('WhereChain2')
        where_not_cloned_relation = double('WhereNotClonedRelation')
        where_chain1 = double('WhereChain1')
        cloned_instances_relation = double('ClonedInstancesRelation')

        # Ensure all account conditions pass but cloned_instances.any? returns false
        # Don't stub subscription.account - let it use the real account
        # This ensures line 710 is executed with the real account object
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        allow(@account).to receive(:current_instance).and_return(double(production?: true))
        allow(@account).to receive(:cloned_instances).and_return(cloned_instances_relation)
        allow(cloned_instances_relation).to receive(:where).with(no_args).and_return(where_chain1)
        allow(where_chain1).to receive(:not).with(cloned_account_id: @account.id).and_return(where_not_cloned_relation)
        allow(where_not_cloned_relation).to receive(:where).with(no_args).and_return(where_chain2)
        allow(where_chain2).to receive(:not).with(status: [InstanceManagement::ClonedInstance.statuses[:trashed], InstanceManagement::ClonedInstance.statuses[:soft_deleted], InstanceManagement::ClonedInstance.statuses[:detached]]).and_return(final_relation)

        subscription.update!(state: Subscription::SUSPENDED)

        # Line 710 should execute: all conditions are evaluated, but .any? returns false
        # So the return statement is executed and no job is enqueued
        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'executes line 710 and continues when all conditions pass (covers line 710)' do
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub validations to prevent errors during cloned_instance creation
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
        allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)

        # Create a real cloned instance with status that is NOT trashed, soft_deleted, or detached
        cloned_account_id = Faker::Number.number(digits: 4).to_i
        FactoryBot.create(:cloned_instance,
                          parent_account_id: @account.id,
                          source_account_id: @account.id,
                          cloned_account_id: cloned_account_id,
                          status: InstanceManagement::ClonedInstance.statuses[:completed])

        # Ensure all conditions on line 710 pass - use real account methods where possible
        allow(subscription).to receive(:account).and_return(@account)
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        current_instance = double('CurrentInstance', production?: true)
        allow(@account).to receive(:current_instance).and_return(current_instance)

        subscription.update!(state: Subscription::SUSPENDED)

        # Line 710 should NOT execute the return (all conditions pass), so job should be enqueued
        jobs = Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances']
        expect(jobs.count).to eq(1)
        job = jobs.first
        args = job['args'].first
        expect(args['action'] || args[:action]).to eq('soft_delete')
        expect(job['account_id']).to eq(@account.id)
      end

      it 'executes line 710 condition chain ensuring all parts are evaluated (covers line 710)' do
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub validations to prevent errors during cloned_instance creation
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
        allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)

        # Create a real cloned instance with status that is NOT trashed, soft_deleted, or detached
        cloned_account_id = Faker::Number.number(digits: 4).to_i
        FactoryBot.create(:cloned_instance,
                          parent_account_id: @account.id,
                          source_account_id: @account.id,
                          cloned_account_id: cloned_account_id,
                          status: InstanceManagement::ClonedInstance.statuses[:completed])

        # Stub subscription.account to return @account, then stub methods on @account
        # This ensures line 710 is executed with the stubbed account
        allow(subscription).to receive(:account).and_return(@account)
        # Ensure instance_management_enabled? returns true
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        # Ensure current_instance exists and is production
        current_instance = double('CurrentInstance', production?: true)
        allow(@account).to receive(:current_instance).and_return(current_instance)
        # The cloned_instances chain will use the real relation since we created a real instance

        # Trigger the callback by updating state to SUSPENDED
        subscription.update!(state: Subscription::SUSPENDED)

        # Line 710 should be fully executed (all conditions evaluated), so job should be enqueued
        jobs = Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances']
        expect(jobs.count).to eq(1)
        job = jobs.first
        expect(job['account_id']).to eq(@account.id)
      end

      it 'executes line 710 with real account object and real query chain (covers line 710)' do
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub validations to prevent errors during cloned_instance creation
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
        allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)

        cloned_account_id = Faker::Number.number(digits: 4).to_i
        FactoryBot.create(:cloned_instance,
                          parent_account_id: @account.id,
                          source_account_id: @account.id,
                          cloned_account_id: cloned_account_id,
                          status: InstanceManagement::ClonedInstance.statuses[:completed])

        # Stub subscription.account to return @account so the stubs on @account work
        # This ensures line 710 executes with the stubbed account methods
        allow(subscription).to receive(:account).and_return(@account)
        # The before block already stubs @account.instance_management_enabled? and @account.current_instance
        # But we need to ensure they're set up correctly
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        current_instance_obj = double('CurrentInstance', production?: true)
        allow(@account).to receive(:current_instance).and_return(current_instance_obj)
        # Don't stub cloned_instances - use the real relation so the real query executes

        # Trigger the callback by updating state to SUSPENDED
        # This will call soft_delete_instances which executes line 710
        subscription.update!(state: Subscription::SUSPENDED)

        jobs = Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances']
        expect(jobs.count).to eq(1)
        job = jobs.first
        expect(job['account_id']).to eq(@account.id)
      end

      it 'executes line 710 without stubbing subscription.account to ensure real code path (covers line 710)' do
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub validations to prevent errors during cloned_instance creation
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
        allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)

        # Create a real cloned instance - this ensures the real ActiveRecord query chain executes
        # The cloned_account_id must be different from @account.id for the query to find it
        # Ensure cloned_account_id is definitely different from @account.id
        cloned_account_id = @account.id + 1000
        FactoryBot.create(:cloned_instance,
                          parent_account_id: @account.id,
                          source_account_id: @account.id,
                          cloned_account_id: cloned_account_id,
                          status: InstanceManagement::ClonedInstance.statuses[:completed])

        # Stub subscription.account to return @account to ensure stubs work
        # This is necessary because subscription.account might return a different instance
        allow(subscription).to receive(:account).and_return(@account)
        # Stub methods directly on @account so they work when subscription.account is called
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        current_instance_obj = double('CurrentInstance', production?: true)
        allow(@account).to receive(:current_instance).and_return(current_instance_obj)
        # Don't stub cloned_instances - use the real relation so the real query executes on line 710

        # Trigger via callback to ensure line 710 is executed in the real context
        # This ensures the actual line 710 code is executed, not just the method
        subscription.update!(state: Subscription::SUSPENDED)

        # Verify line 710 was executed by checking if job was enqueued
        # Since all conditions pass, the return is NOT executed, so job should be enqueued
        jobs = Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances']
        expect(jobs.count).to eq(1)
        job = jobs.first
        expect(job['account_id']).to eq(@account.id)
      end

      it 'does not enqueue soft_delete when account is not on production instance' do
        allow(@account).to receive(:current_instance).and_return(double(production?: false))

        subscription.update!(state: Subscription::SUSPENDED)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'executes line 710 when current_instance is nil (covers line 710 safe navigation)' do
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub subscription.account to ensure stubs work
        allow(subscription).to receive(:account).and_return(@account)
        # Ensure instance_management_enabled? returns true
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        # Set current_instance to nil to test the safe navigation operator
        allow(@account).to receive(:current_instance).and_return(nil)

        # Trigger the callback
        subscription.update!(state: Subscription::SUSPENDED)

        # Line 710 should execute: instance_management_enabled? is true,
        # but current_instance&.production? is nil (falsy), so return early
        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'executes line 710 with real cloned_instances query returning false (covers line 710)' do
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub validations to prevent errors during cloned_instance creation
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
        allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)

        # Create a cloned instance with status that IS in the excluded list (trashed)
        # This ensures the query returns false
        cloned_account_id = @account.id + 1000
        FactoryBot.create(:cloned_instance,
                          parent_account_id: @account.id,
                          source_account_id: @account.id,
                          cloned_account_id: cloned_account_id,
                          status: InstanceManagement::ClonedInstance.statuses[:trashed])

        # Stub subscription.account to ensure stubs work
        allow(subscription).to receive(:account).and_return(@account)
        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        current_instance_obj = double('CurrentInstance', production?: true)
        allow(@account).to receive(:current_instance).and_return(current_instance_obj)
        # Don't stub cloned_instances - use the real relation so the real query executes

        # Trigger the callback
        subscription.update!(state: Subscription::SUSPENDED)

        # Line 710 should execute: first two conditions pass,
        # but cloned_instances query returns false (instance is trashed), so return early
        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'does not enqueue soft_delete when no active sandboxes exist' do
        # Ensure subscription starts in a different state
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub to return false for any? (no active sandboxes or only default instance)
        final_relation = double('FinalRelation', any?: false)
        where_chain2 = double('WhereChain2')
        where_not_cloned_relation = double('WhereNotClonedRelation')
        where_chain1 = double('WhereChain1')
        cloned_instances_relation = double('ClonedInstancesRelation')

        # Stub on subscription.account (not @account) since that's what the callback uses
        allow(subscription).to receive(:account).and_return(@account)
        allow(@account).to receive(:cloned_instances).and_return(cloned_instances_relation)
        # Stub where.not correctly: where(no_args) returns WhereChain, then not(...) is called
        allow(cloned_instances_relation).to receive(:where).with(no_args).and_return(where_chain1)
        allow(where_chain1).to receive(:not).with(cloned_account_id: @account.id).and_return(where_not_cloned_relation)
        allow(where_not_cloned_relation).to receive(:where).with(no_args).and_return(where_chain2)
        allow(where_chain2).to receive(:not).with(status: [InstanceManagement::ClonedInstance.statuses[:trashed], InstanceManagement::ClonedInstance.statuses[:soft_deleted], InstanceManagement::ClonedInstance.statuses[:detached]]).and_return(final_relation)

        subscription.update!(state: Subscription::SUSPENDED)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'enqueues soft_delete when active sandboxes exist (covers line 710 condition)' do
        # Ensure subscription starts in a different state
        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        # Stub to return true for any? (active sandboxes exist)
        final_relation = double('FinalRelation', any?: true)
        where_chain2 = double('WhereChain2')
        where_not_cloned_relation = double('WhereNotClonedRelation')
        where_chain1 = double('WhereChain1')
        cloned_instances_relation = double('ClonedInstancesRelation')

        # Stub on subscription.account (not @account) since that's what the callback uses
        allow(subscription).to receive(:account).and_return(@account)
        allow(@account).to receive(:cloned_instances).and_return(cloned_instances_relation)
        # Stub where.not correctly: where(no_args) returns WhereChain, then not(...) is called
        allow(cloned_instances_relation).to receive(:where).with(no_args).and_return(where_chain1)
        allow(where_chain1).to receive(:not).with(cloned_account_id: @account.id).and_return(where_not_cloned_relation)
        allow(where_not_cloned_relation).to receive(:where).with(no_args).and_return(where_chain2)
        allow(where_chain2).to receive(:not).with(status: [InstanceManagement::ClonedInstance.statuses[:trashed], InstanceManagement::ClonedInstance.statuses[:soft_deleted], InstanceManagement::ClonedInstance.statuses[:detached]]).and_return(final_relation)

        subscription.update!(state: Subscription::SUSPENDED)

        jobs = Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances']
        expect(jobs.count).to eq(1)
        job = jobs.first
        args = job['args'].first
        expect(args['action'] || args[:action]).to eq('soft_delete')
        expect(args['deleted_via'] || args[:deleted_via]).to eq('suspension')
      end
    end

    context 'on reactivation' do
      let(:where_not_relation) { double('WhereNotRelation') }
      let(:where_status_relation) { double('WhereStatusRelation') }
      let(:where_json_relation) { double('WhereJsonRelation') }
      let(:where_chain) { double('WhereChain') }
      let(:cloned_instances_relation) { double('ClonedInstancesRelation') }

      before do
        allow(subscription).to receive(:enterprise_plan?).and_return(true)
        # Stub on subscription.account (not @account) since that's what the callback uses
        allow(subscription).to receive(:account).and_return(@account)
        allow(@account).to receive(:cloned_instances).and_return(cloned_instances_relation)
        # Stub where.not correctly: where(no_args) returns WhereChain, then not(...) is called
        allow(cloned_instances_relation).to receive(:where).with(no_args).and_return(where_chain)
        allow(where_chain).to receive(:not).with(cloned_account_id: @account.id).and_return(where_not_relation)

        # When changing from SUSPENDED to ACTIVE, soft_delete_instances callback also fires
        # We need to stub the chain for that callback too
        final_relation_for_soft_delete = double('FinalRelationForSoftDelete', any?: false)
        where_chain2_for_soft_delete = double('WhereChain2ForSoftDelete')
        allow(where_not_relation).to receive(:where).with(no_args).and_return(where_chain2_for_soft_delete)
        allow(where_chain2_for_soft_delete).to receive(:not).with(status: [InstanceManagement::ClonedInstance.statuses[:trashed], InstanceManagement::ClonedInstance.statuses[:soft_deleted], InstanceManagement::ClonedInstance.statuses[:detached]]).and_return(final_relation_for_soft_delete)
      end

      it 'enqueues restore_deleted only when there is a system soft-deleted sandbox' do
        # Ensure subscription starts in SUSPENDED state
        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        allow(where_not_relation).to receive(:where).with(status: InstanceManagement::ClonedInstance.statuses[:soft_deleted]).and_return(where_status_relation)
        allow(where_status_relation).to receive(:where).with("JSON_EXTRACT(additional_data, '$.deleted_via') IS NOT NULL").and_return(where_json_relation)
        allow(where_json_relation).to receive(:exists?).and_return(true)

        subscription.update!(state: Subscription::ACTIVE)

        jobs = Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances']
        expect(jobs.count).to eq(1)
        job = jobs.first
        args = job['args'].first
        # SidekiqWorker.enqueue moves account_id to top-level job hash, not in params
        expect(args['action'] || args[:action]).to eq('restore_deleted')
        expect(job['account_id']).to eq(@account.id)
      end

      it 'does not enqueue restore_deleted when no system soft-deleted sandbox exists' do
        allow(where_not_relation).to receive(:where).with(status: InstanceManagement::ClonedInstance.statuses[:soft_deleted]).and_return(where_status_relation)
        allow(where_status_relation).to receive(:where).with("JSON_EXTRACT(additional_data, '$.deleted_via') IS NOT NULL").and_return(where_json_relation)
        allow(where_json_relation).to receive(:exists?).and_return(false)

        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        subscription.update!(state: Subscription::ACTIVE)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'does not enqueue restore_deleted for non-enterprise plans' do
        allow(subscription).to receive(:enterprise_plan?).and_return(false)
        allow(where_not_relation).to receive(:where).with(status: InstanceManagement::ClonedInstance.statuses[:soft_deleted]).and_return(where_status_relation)
        allow(where_status_relation).to receive(:where).with("JSON_EXTRACT(additional_data, '$.deleted_via') IS NOT NULL").and_return(where_json_relation)
        allow(where_json_relation).to receive(:exists?).and_return(true)

        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        subscription.update!(state: Subscription::ACTIVE)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'does not enqueue restore_deleted when instance management is disabled (covers line 727)' do
        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        allow(@account).to receive(:instance_management_enabled?).and_return(false)
        allow(subscription).to receive(:account).and_return(@account)

        subscription.update!(state: Subscription::ACTIVE)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'does not enqueue restore_deleted when account is not on production instance (covers line 727)' do
        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        allow(@account).to receive(:current_instance).and_return(double(production?: false))
        allow(subscription).to receive(:account).and_return(@account)

        subscription.update!(state: Subscription::ACTIVE)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'does not enqueue restore_deleted when current_instance is nil (covers line 727)' do
        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        allow(@account).to receive(:instance_management_enabled?).and_return(true)
        allow(@account).to receive(:current_instance).and_return(nil)
        allow(subscription).to receive(:account).and_return(@account)

        subscription.update!(state: Subscription::ACTIVE)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'does not enqueue restore_deleted when instance management is disabled' do
        allow(@account).to receive(:instance_management_enabled?).and_return(false)

        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        subscription.update!(state: Subscription::ACTIVE)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'does not enqueue restore_deleted when account is not on production instance' do
        allow(@account).to receive(:current_instance).and_return(double(production?: false))

        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        subscription.update!(state: Subscription::ACTIVE)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'does not enqueue restore_deleted when sandbox has no deleted_via (user-initiated deletion)' do
        # Stub to return false for exists? (no system-deleted sandbox)
        allow(where_not_relation).to receive(:where).with(status: InstanceManagement::ClonedInstance.statuses[:soft_deleted]).and_return(where_status_relation)
        allow(where_status_relation).to receive(:where).with("JSON_EXTRACT(additional_data, '$.deleted_via') IS NOT NULL").and_return(where_json_relation)
        allow(where_json_relation).to receive(:exists?).and_return(false)

        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        subscription.update!(state: Subscription::ACTIVE)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'does not enqueue restore_deleted when sandbox deleted_via is null in JSON' do
        # Stub to return false for exists? (null deleted_via means not system-deleted)
        allow(where_not_relation).to receive(:where).with(status: InstanceManagement::ClonedInstance.statuses[:soft_deleted]).and_return(where_status_relation)
        allow(where_status_relation).to receive(:where).with("JSON_EXTRACT(additional_data, '$.deleted_via') IS NOT NULL").and_return(where_json_relation)
        allow(where_json_relation).to receive(:exists?).and_return(false)

        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        subscription.update!(state: Subscription::ACTIVE)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end

      it 'enqueues restore_deleted for most recent system soft-deleted sandbox when multiple exist' do
        # Ensure subscription starts in SUSPENDED state
        subscription.update!(state: Subscription::SUSPENDED)
        Sidekiq::Worker.clear_all

        # The worker will find the most recent one, but we just need to verify it enqueues
        allow(where_not_relation).to receive(:where).with(status: InstanceManagement::ClonedInstance.statuses[:soft_deleted]).and_return(where_status_relation)
        allow(where_status_relation).to receive(:where).with("JSON_EXTRACT(additional_data, '$.deleted_via') IS NOT NULL").and_return(where_json_relation)
        allow(where_json_relation).to receive(:exists?).and_return(true)

        subscription.update!(state: Subscription::ACTIVE)

        jobs = Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances']
        expect(jobs.count).to eq(1)
        job = jobs.first
        args = job['args'].first
        # SidekiqWorker.enqueue moves account_id to top-level job hash, not in params
        expect(args['action'] || args[:action]).to eq('restore_deleted')
        expect(job['account_id']).to eq(@account.id)
      end

      it 'does not enqueue restore_deleted when subscription changes from non-suspended state' do
        # Callback only triggers when changing FROM suspended state
        allow(where_not_relation).to receive(:where).with(status: InstanceManagement::ClonedInstance.statuses[:soft_deleted]).and_return(where_status_relation)
        allow(where_status_relation).to receive(:where).with("JSON_EXTRACT(additional_data, '$.deleted_via') IS NOT NULL").and_return(where_json_relation)
        allow(where_json_relation).to receive(:exists?).and_return(true)

        subscription.update!(state: Subscription::TRIAL)
        Sidekiq::Worker.clear_all

        subscription.update!(state: Subscription::ACTIVE)

        expect(Sidekiq::Queues.jobs_by_worker['InstanceManagement::UpdateClonedInstances'].count).to eq(0)
      end
    end
  end

  context'#convert_to_free' do

    it 'should subscription convert to free account if card number present' do
      subscription = @account.subscription
      expect(subscription.state).to eq(Subscription::TRIAL)
      allow(subscription).to receive(:card_number).and_return 'valid card'
      subscription.convert_to_free
      expect(subscription.state).to eq(Subscription::TRIAL)
      expect(subscription.asset_size).to eq(0)
      expect(subscription.agent_limit).to eq(Subscription::AGENTS_FOR_FREE_PLAN)
      expect(subscription.requester_limit).to eq(Subscription::REQUESTERS_FOR_FREE_PLAN)
    end

    it 'should subscription convert to free account if card number blank' do
      subscription = @account.subscription
      allow(subscription).to receive(:card_number).and_return nil
      expect(subscription.state).to eq(Subscription::TRIAL)
      subscription.convert_to_free
      expect(subscription.state).to eq(Subscription::FREE)
      expect(subscription.asset_size).to eq(0)
      expect(subscription.agent_limit).to eq(Subscription::AGENTS_FOR_FREE_PLAN)
      expect(subscription.requester_limit).to eq(Subscription::REQUESTERS_FOR_FREE_PLAN)
    end

    it 'fetch Monthly revenue for subscription plan' do
      currencie = Subscription::Currency.first
      expect(Subscription.fetch_monthly_revenue(currencie)).to eq 0
    end
  end

  context'#not editable plan' do
    it 'should return true if not editable plan have reseller paid account' do
      subscription = @account.subscription
      allow_any_instance_of(Account).to receive(:reseller_paid_account?).and_return true
      expect(subscription.not_editable_plan?).to eq true
    end

    it 'should return true when auto collection on true and ubx enabled' do
      subscription = @account.subscription
      stub_ubx_call(200, ubx_subscription_object.dig(:subscription))
      allow(subscription).to receive(:auto_collection_off_or_non_renewing?).and_return true
      expect(subscription.not_editable_plan?).to eq true
    end

    it 'should return false when auto collection off and ubx enabled' do
      subscription = @account.subscription
      allow(subscription).to receive(:auto_collection_off_or_non_renewing?).and_return false
      stub_ubx_call(200, ubx_subscription_object.dig(:subscription))
      expect(subscription.not_editable_plan?).to eq false
    end
  end

  context'#availabile free agent' do

    it 'should return 0 when free agent is less than full time agent' do
      subscription = @account.subscription
      expect(subscription.available_free_agents).to eq 0
    end

    it 'should return (free_agent - full time agent) when free agent greater than full time agent' do
      subscription = @account.subscription
      full_time_agent = @account.subscription.agent_limit || account.full_time_agents.count
      subscription.free_agents = 10 + full_time_agent
      expect(subscription.available_free_agents).to eq((subscription.free_agents - full_time_agent).to_s + ' available')
    end
  end

  context 'business agents plan' do
    it 'should return true for pro/enterprise' do
      [:pro, :enterprise].each do |plan|
        expect(Subscription.business_agents_addon_plan?(plan.to_s)).to be_truthy
      end
    end
    it 'should return false for started/growth' do
      [:starter, :growth].each do |plan|
        expect(Subscription.business_agents_addon_plan?(plan.to_s)).to be_falsy
      end
    end
  end

  context 'itim plan' do
    it 'returns true for growth, pro, and enterprise' do
      %i[growth pro enterprise].each do |plan|
        expect(Subscription.itim_plan?(plan.to_s)).to be_truthy
      end
    end

    it 'returns false for starter, sprout, and other non-ITIM plans' do
      %i[starter sprout core businessteampro].each do |plan|
        expect(Subscription.itim_plan?(plan.to_s)).to be_falsy
      end
    end
  end

  context '#fsitim_addon_id' do
    let(:subscription) { @account.subscription }
    let(:currency_name) { 'USD' }
    before { allow(subscription).to receive(:currency_name).and_return(currency_name) }

    it 'returns addon id with addon_name, currency, and default monthly period' do
      expect(subscription.fsitim_addon_id(:pro, nil)).to eq('fsitim_pro_usd_monthly')
    end

    context 'when subscription currency is used' do
      let(:currency_name) { 'EUR' }

      it 'uses subscription currency when addon_currency is nil' do
        expect(subscription.fsitim_addon_id(:enterprise, nil)).to eq('fsitim_enterprise_eur_monthly')
      end
    end

    it 'uses explicit addon_currency and renewal_period when provided' do
      period = Billing::Subscription::BILLING_PERIOD[12]
      expect(subscription.fsitim_addon_id('growth', 'gbp', period)).to eq("fsitim_growth_gbp_#{period}")
    end
  end

  context'#can subscription downgrade now' do

    it 'should retrun false if ubx enabled and subscription plan active' do
      subscription = @account.subscription
      allow(subscription).to receive(:active?).and_return true
      expect(subscription.can_downgrade_now?).to eq false
    end

    it 'return true when subscription is not active and ubx disabled ' do
      subscription = @account.subscription
      allow(subscription).to receive(:active?).and_return false
      expect(subscription.can_downgrade_now?).to eq true
    end
  end

  context 'push data to central' do
    before(:each) do
      @account.subscription.update(state: Subscription::TRIAL)
      Sidekiq::Worker.clear_all
    end

    it 'should send data to central Global Sidekiq Worker when account shard is not ready' do
      ShardMapping.fetch_by_account_id(@account.id).update!(status: ShardMapping::STATUS_CODE[:not_found])
      expect(Rails.logger).to receive(:tagged).at_least(:once)
      expect(GlobalSidekiqWorker).to receive(:enqueue).at_least(:once)
      @account.subscription.update(state: Subscription::SUSPENDED)
      expect(Sidekiq::Queues.jobs_by_worker['FreshPipe'].count).to eq(1)
    end

    it 'should not send data to Global Sidekiq Worker when account shard is ready ' do
      ShardMapping.fetch_by_account_id(@account.id).update!(status: ShardMapping::STATUS_CODE[:ok])
      expect(GlobalSidekiqWorker).not_to receive(:enqueue).with(FreshPipe, anything)
      @account.subscription.update(state: Subscription::SUSPENDED)
      expect(Sidekiq::Queues.jobs_by_worker['FreshPipe'].count).to eq(2)
    end

    after(:each) do
      @account.subscription.update(state: Subscription::TRIAL)
      Sidekiq::Worker.clear_all
    end
  end

  context 'suspicious state change case' do
    it 'should set redis key for suspicious state change' do
      allow_any_instance_of(Account).to receive(:created_at).and_return(Time.zone.now)
      @account.subscription.update(state: Subscription::ACTIVE)
      expect(BaseRedis.key_exists?(Redis::RedisKeys.key(:subscription_state_spam_watcher, @account.id))).to eq(true)
    ensure
      BaseRedis.del(Redis::RedisKeys.key(:subscription_state_spam_watcher, @account.id))
    end
  end

  context'#update asset plan' do
    before_all do
      subscription_asset_plans = @account.subscription.subscription_asset_plans
      subscription_asset_plans.delete_all
      @account.subscription.reload
    end

    it 'should create asset plan with asset plan quantity' do
      itil_subscription = @account.itil_subscription
      itil_subscription.asset_limit = 900
      itil_subscription.save!
      plan = SubscriptionPlan.find_by(name: 'Enterprise')
      subscription = @account.subscription
      subscription.subscription_plan = plan
      subscription.state = 'active'
      subscription.subscription_asset_plans.new({asset_plan_id: asset_pack.first.id, quantity: 2})
      subscription.save!
      expect(@account.subscription.subscription_asset_plans.first.quantity).to eq(2)
    end

    it 'should update the subscription plan with asset pack' do
      itil_subscription = @account.itil_subscription
      itil_subscription.asset_limit = 1500
      itil_subscription.save!
      plan = SubscriptionPlan.find_by(name: 'Pro')
      subscription = @account.subscription
      subscription.subscription_plan = plan
      subscription.state = 'active'
      subscription.subscription_asset_plans.create({asset_plan_id: asset_pack.first.id, quantity: 3})
      subscription.save!
      subscription.subscription_asset_plans.first.update(quantity: 5)
      expect(@account.subscription.subscription_asset_plans.first.quantity).to eq(5)
    end

    it 'no asset plan with starter plan' do
      itil_subscription = @account.itil_subscription
      itil_subscription.asset_limit = 0
      itil_subscription.save!
      plan = SubscriptionPlan.find_by(name: 'Starter')
      subscription = @account.subscription
      subscription.subscription_plan = plan
      subscription.state = 'active'
      subscription.save!
      expect(@account.subscription.subscription_asset_plans.size).to eq(0)
    end
  end

  context 'create churn ticket' do
    before(:each) do
      @account.subscription.update(state: 'active')
      @account.subscription.reload
    end

    it 'should not create churn ticket on subscription not suspended' do
      subscription = @account.subscription
      allow(subscription).to receive(:applicable_env?).and_return true
      expect(subscription).not_to receive(:create_fd_churn_ticket)
      subscription.update(state: 'trail')
    end

    it 'should not create churn ticket on subscription suspended if not environment' do
      subscription = @account.subscription
      allow(subscription).to receive(:applicable_env?).and_return false
      expect(subscription).not_to receive(:create_fd_churn_ticket)
      subscription.update(state: 'suspended')
    end

    it 'create churn ticket on subscription suspended' do
      subscription = @account.subscription
      allow(Rails.env).to receive(:production?).and_return true
      allow(subscription).to receive(:applicable_env?).and_return true
      expect(subscription).to receive(:create_fd_churn_ticket).at_least(:once)
      subscription.update(state: 'suspended')
    end
  end

  context 'create deleted customers info' do
    before(:each) do
      @account.subscription.update(state: 'active')
      @account.subscription.reload
    end

    it 'should not deleted customers info on subscription not suspended' do
      subscription = @account.subscription
      DeletedCustomers.delete(account_id: @account.id)
      subscription.update(state: 'trail')
      customer_info = DeletedCustomers.find_by(account_id: @account.id)
      expect(customer_info).to be_nil
    end

    it 'should not create churn ticket on subscription suspended' do
      subscription = @account.subscription
      subscription.update(state: 'suspended')
      customer_info = DeletedCustomers.find_by(account_id: @account.id)
      expect(customer_info).to be_present
      expect(customer_info.account_id).to be(@account.id)
      DeletedCustomers.delete(account_id: @account.id)
    end

    it 'should raised exception on subscription suspended if not created deleted customer info' do
      subscription = @account.subscription
      allow(DeletedCustomers).to receive(:new).and_return(nil)
      expect(Rails.logger).to receive(:error).at_least(:once)
      subscription.update(state: 'suspended')
    end
  end

  context 'im reverse sync' do
    before(:each) do
      @account.subscription.update(state: 'suspended')
      @account.subscription.reload
    end

    it 'should update the agent limit on reverse sync' do
      @account.subscription.send(:im_reverse_sync, nil , nil, {agent_limit: 10}.with_indifferent_access)
      expect(@account.reload.subscription.agent_limit).to eq(10)
    end

    it 'should not send IntegrationCenter addon if not present' do
      subscription = @account.subscription
      expect(Billing::Handler::Addons::IntegrationCenter).not_to receive(:call)
      subscription.state = 'active'
      subscription.save
      @account.subscription.update(state: 'suspended')
    end
  end

  context '#retrieve_addon_price' do
    before(:each) do
      @account.subscription.addons = [Subscription::Addon.find_by(name: 'Freddy Copilot')]
      @account.subscription.subscription_plan_id = 14
      @account.subscription.save
      @account.subscription.reload
    end

    it 'should retrive addon price when ubx enabled' do
      addon = Subscription::Addon.where(name: 'Custom Ssl')
      allow(Billing::Service::AddonService).to receive(:addon_amount).and_return(100)
      expect(@account.subscription.send(:retrieve_addon_price, addon)).to eq(1.0)
    end

    it 'remove day pass discount' do
      BaseRedis.set_key(Itil::RedisKeys::DAY_PASS_DISCOUNTED_ACCS % {account_id: @account.id}, true)
      @account.subscription.subscription_plan_id = 13
      @account.subscription.save!
      expect(BaseRedis.key_exists?(Itil::RedisKeys::DAY_PASS_DISCOUNTED_ACCS % {account_id: @account.id})).to be_falsey
    ensure
      @account.subscription.subscription_plan_id = 14
      @account.subscription.save!
    end
  end

  context '# push to central changes on currency change' do
    after(:all) do
      @account.subscription.renewal_period = 1
      @account.subscription.subscription_currency_id = 1
      @account.subscription.save!
    end
    it 'should change the currency' do
      allow_any_instance_of(Account).to receive(:reverse_sync_for_im_sandbox_accounts?).and_return(true)
      @account.subscription.subscription_currency_id = 2
      @account.subscription.save!
      expect(@account.subscription.reload.subscription_currency_id).to eq(2)
    end

    it 'should change the renewal period' do
      @account.subscription.renewal_period = 2
      @account.subscription.save!
      expect(@account.subscription.reload.renewal_period).to eq(2)
    end
  end

  context '#set_renewal_at' do
    it 'should not set renewal_at if already updated' do
      expect(@account.subscription.send(:set_renewal_at)).to eq(nil)
    end

    it 'should not set renewal_at for active plan' do
      subscription = @account.subscription
      subscription.next_renewal_at = nil
      @account.subscription.update(state: 'active')
      @account.subscription.sneaky_save_and_clear_cache
      @account.subscription.reload
      expect(@account.subscription.send(:set_renewal_at)).to be_truthy
    end

    it 'should set renewal_at for trial' do
      subscription = @account.subscription
      subscription.next_renewal_at = nil
      @account.subscription.sneaky_save_and_clear_cache
      @account.subscription.reload
      expect(@account.subscription.send(:set_renewal_at)).to be_truthy
    end
  end

  context '#set_billing_info' do
    it 'should set card number to nil' do
      card = OpenStruct.new({masked_number: nil, expiry_month: 1, expiry_year: '2000'})
      @account.subscription.send(:set_billing_info, card)
      expect(@account.subscription.card_number).to eq(nil)
      expect(@account.subscription.card_expiration).not_to eq(nil)
    end

    it 'should set card number' do
      card = OpenStruct.new({masked_number: '1234****', expiry_month: 1, expiry_year: '2000'})
      @account.subscription.send(:set_billing_info, card)
      expect(@account.subscription.card_number).to eq('1234****')
      expect(@account.subscription.card_expiration).not_to eq(nil)
    end

    it 'should return unified site' do
      allow_any_instance_of(Account).to receive(:unified_billing_enabled?).and_return true
      expect(@account.subscription.send(:billing_url, @account.subscription.id)).to be_present
    end
  end

  context '#downgrade_surveys' do
    it 'should not enqueue downgrade job if flag is not enabled' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(false)
      @account.subscription.save!
      expect(Sidekiq::Queues.jobs_by_worker['Csat::DowngradeWorker'].count).to eq(0)
    end

    it 'should not enqueue downgrade job if plan has not changed' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      @account.subscription.save!
      expect(Sidekiq::Queues.jobs_by_worker['Csat::DowngradeWorker'].count).to eq(0)
    end

    it 'should enqueue downgrade job if flag is enabled and plan has changed' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      subscription = @account.subscription
      plan_name = (subscription.plan_name == SubscriptionPlan::SUBSCRIPTION_PLANS[:starter]) ? SubscriptionPlan::SUBSCRIPTION_PLANS[:enterprise] : SubscriptionPlan::SUBSCRIPTION_PLANS[:starter]
      subscription.plan_id = SubscriptionPlan.where(name: plan_name).pick(:id)
      subscription.save!
      expect(Sidekiq::Queues.jobs_by_worker['Csat::DowngradeWorker'].count).to eq(1)
    end
  end

  context 'fs-devops-sync' do
    it 'should call update_devops_account in after_commit on update if devops_platform is enabled and state is changed' do
      allow_any_instance_of(Account).to receive(:devops_platform_enabled?).and_return(true)
      subscription = @account.subscription
      expect(subscription).to receive(:update_devops_account)
      subscription.update(state: Subscription::SUSPENDED)
    end

    it 'should not call update_devops_account in after_commit on update if devops_platform is disabled' do
      allow_any_instance_of(Account).to receive(:devops_platform_enabled?).and_return(false)
      subscription = @account.subscription
      expect(subscription).not_to receive(:update_devops_account)
      subscription.update(state: Subscription::SUSPENDED)
    end

    it 'should call update_devops_account in after_commit on update if subscription_plan_id is changed' do
      allow_any_instance_of(Account).to receive(:devops_platform_enabled?).and_return(true)
      subscription = @account.subscription
      expect(subscription).to receive(:update_devops_account)
      subscription.update(subscription_plan_id: 2)
    end

    it 'should not call update_devops_account in after_commit on update if subscription_plan_id is not changed and state is not changed' do
      allow_any_instance_of(Account).to receive(:devops_platform_enabled?).and_return(true)
      subscription = @account.subscription
      expect(subscription).not_to receive(:update_devops_account)
      subscription.update(ubx_subscription_id: Faker::Number.number(digits: 8))
    end

    it 'should update account service with suspended status and current plan' do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:devops_platform).and_return(true)
      subscription = @account.subscription
      subscription.state = Subscription::SUSPENDED
      expect(DevopsPlatform::Public::AccountService).to receive(:update).with({ 'status': DevopsPlatform::Public::Constants::ACCOUNT_STATUS[:suspended], plan: ::SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[subscription.subscription_plan_id] })
      subscription.safe_send :update_devops_account
    end

    context 'when account is MSP' do
      before do
        allow(Account.current).to receive(:mode).and_return('msp')
        allow_any_instance_of(Subscription).to receive(:subscription_plan).and_return(double(display_name: 'Core'))
        allow_any_instance_of(Subscription).to receive(:account).and_return(@account)
        allow_any_instance_of(Account).to receive(:subscription_from_cache).and_return(@account.subscription)
        allow_any_instance_of(Subscription).to receive(:subscription_currency_id).and_return(1)
      end

      it 'returns the MSP daypass addon id' do
        subscription = @account.subscription
        expect(subscription.daypass_addon_id).to eq('msp_core_daypass_usd')
      end
    end

    context 'when day pass is discounted' do
      before do
        allow_any_instance_of(Account).to receive(:current).and_return(@account)
        allow_any_instance_of(Subscription).to receive(:day_pass_discounted?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return('discounted_daypass')
      end

      it 'returns the discounted daypass addon id from Redis' do
        subscription = @account.subscription
        expect(subscription.daypass_addon_id).to eq('discounted_daypass')
      end
    end

    context 'when neither MSP nor discounted' do
      before do
        allow_any_instance_of(Subscription).to receive(:subscription_plan).and_return(double(display_name: 'Pro'))
      end

      it 'returns the subscription plan display name in lowercase' do
        subscription = @account.subscription
        expect(subscription.daypass_addon_id).to eq('pro')
      end
    end
  end

  describe '#ticket-field-suggestions', :sidekiq_testing_inline do
    context 'should not remove tfs config fields' do
      it 'feature is not enabled' do
        subscription = @account.subscription
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(false)
        expect { subscription.send(:remove_tfs_config_fields) }.not_to raise_error
      end

      it 'pro plan is not changed' do
        subscription = @account.subscription
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        expect { subscription.send(:remove_tfs_config_fields) }.not_to raise_error
      end

      it 'pro plan is changed and ml_tfs_config is not present' do
        subscription = @account.subscription
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        subscription.plan_id = SubscriptionPlan.where(name: SubscriptionPlan::SUBSCRIPTION_PLANS[:pro]).pick(:id)
        subscription.save(validate: false)
        expect { subscription.send(:remove_tfs_config_fields) }.not_to raise_error
      end

      it 'pro plan is changed and ml_tfs_config is present, but allowed and eligible fields not having priority,impact & urgency' do
        subscription = @account.subscription
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        current_plan_id = subscription.plan_id
        subscription.plan_id = SubscriptionPlan.where(name: SubscriptionPlan::SUBSCRIPTION_PLANS[:pro]).pick(:id)
        subscription.save(validate: false)
        initial_config = {
          fields: %w[category],
          eligible_fields: %w[category],
          trained_data: [
            { name: 'category', model_trained: true, training_issue: nil }
          ],
          threshold: 'high',
          enabled: true
        }
        allow(Config).to receive(:ml_tfs).and_return(double(config: initial_config, save: true))
        expect { subscription.send(:remove_tfs_config_fields) }.not_to raise_error
      ensure
        subscription.plan_id = current_plan_id
        subscription.save(validate: false)
      end
    end

    context 'should remove tfs config fields' do
      it 'pro plan is changed and ml_tfs_config is present, allowed and eligible fields having priority & impact' do
        subscription = @account.subscription
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        current_plan_id = subscription.plan_id
        subscription.plan_id = SubscriptionPlan.where(name: SubscriptionPlan::SUBSCRIPTION_PLANS[:pro]).pick(:id)
        subscription.save(validate: false)
        initial_config = {
          fields: %w[priority category],
          eligible_fields: %w[impact category],
          trained_data: [
            { name: 'category', model_trained: true, training_issue: nil }
          ],
          threshold: 'high',
          enabled: true
        }
        ml_tfs_config = double(config: initial_config)
        allow(ml_tfs_config).to receive(:save)
        allow(Config).to receive(:ml_tfs).and_return(ml_tfs_config)
        subscription.send(:remove_tfs_config_fields)
        expect(ml_tfs_config).to have_received(:save)
        expect(ml_tfs_config.config[:eligible_fields]).to be_eql(['category'])
        expect(ml_tfs_config.config[:fields]).to be_eql(['category'])
      ensure
        subscription.plan_id = current_plan_id
        subscription.save(validate: false)
      end

      it 'pro plan is changed and ml_tfs_config is present, eligible fields alone having priority' do
        subscription = @account.subscription
        allow_any_instance_of(Account).to receive(:tfs_enabled?).and_return(true)
        current_plan_id = subscription.plan_id
        subscription.plan_id = SubscriptionPlan.where(name: SubscriptionPlan::SUBSCRIPTION_PLANS[:pro]).pick(:id)
        subscription.save(validate: false)
        initial_config = {
          fields: %w[category],
          eligible_fields: %w[priority category],
          trained_data: [
            { name: 'category', model_trained: true, training_issue: nil }
          ],
          threshold: 'high',
          enabled: true
        }
        ml_tfs_config = double(config: initial_config)
        allow(ml_tfs_config).to receive(:save)
        allow(Config).to receive(:ml_tfs).and_return(ml_tfs_config)
        subscription.send(:remove_tfs_config_fields)
        expect(ml_tfs_config).to have_received(:save)
        expect(ml_tfs_config.config[:eligible_fields]).to be_eql(['category'])
        expect(ml_tfs_config.config[:fields]).to be_eql(['category'])
      ensure
        subscription.plan_id = current_plan_id
        subscription.save(validate: false)
      end
    end
  end
end
