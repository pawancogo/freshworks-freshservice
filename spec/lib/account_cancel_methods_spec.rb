# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe AccountCancelMethods do
  include SandboxHelper

  let(:mock_instance) do
    object = Object.new.extend(AccountCancelMethods)
    object.extend(Sandbox::HelperMethods)
  end

  before_all do
    ActsAsTenant.current_tenant = @account
    @account.clear_sandbox_v2!

    @account.make_current
  end

  class ExecutingAccount
    def initialize
      @id = rand(200..500)
      @sandbox_account_id = @id
      @subscription = Subscription.new
      ws = Workspace.new({ name: 'Global Settings', account_id: @id, display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE })
      ws.save!
      @workspaces = Array(ws)
    end

    def id
      @id
    end

    def sandbox_account_id
      @sandbox_account_id
    end

    def subscription
      @subscription
    end

    def workspaces
      @workspaces
    end

    def fsitim_addon
      Account.current.fsitim_addon || {}
    end

    def fsitim_addon_enabled?
      Account.current.fsitim_addon_enabled?
    end

    def subscription_from_cache
      Account.current.subscription_from_cache
    end

    def itam_powered_from_device42?
      Account.current.itam_powered_from_device42?
    end

    def itim_usage_details
      {'free_itim_provided' => 100, 'total_itim_consumed' => 110, 'total_itim_count_including_free_and_paid' => 120, 'itim_packs_required' => 1, 'plan_name' => 'Enterprise'}.with_indifferent_access
    end

    def ws_sandbox?(_workspace = nil)
      false
    end

    def mode
      'itsm'
    end
  end

  describe 'ESM Cases' do

    before_all do
      @global_ws = Workspace.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      @primary_ws = Workspace.find_by(primary: true)
    end

    it 'should schedule_cleanup' do
      allow_any_instance_of(Subscription).to receive(:update).and_return(false)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      response = mock_instance.safe_send(:schedule_cleanup)
      expect(response).not_to be_nil
    end

    it 'should clear_account_data' do
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      result = mock_instance.safe_send(:clear_account_data)
      expect(result).not_to be_nil
    end

    it 'should clear_account_data - no sandbox' do
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(false)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      result = mock_instance.safe_send(:clear_account_data)
      expect(result).not_to be_nil
    end
  end

  describe 'raise downgrade tickets' do

    before_all do
      @account.make_current
      @global_ws = Workspace.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE)
      @primary_ws = Workspace.find_by(primary: true)
    end

    it 'raise ticket for downgrade esm account TC-61807592' do
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(Account.current.subscription)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content)
      expect(result).to match("IT Agents:")
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, {sandbox: 10, copilot: 10})
      expect(result).to match("Additional Sandbox instances: 10")
      expect(result).to match("Freddy AI Copilot licenses: 10")
    end

    it 'raise ticket for esm cloud account with plan_id params' do
      executing_account = ExecutingAccount.new
      allow(mock_instance).to receive(:executing_account).and_return(executing_account)
      allow(executing_account).to receive(:ws_sandbox?).and_return(true)
      allow(executing_account).to receive(:esm_cloud_type?).and_return(true)
      allow(executing_account).to receive(:allowed_to_add_esm_addon?).and_return(false)
      allow(executing_account).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow(executing_account).to receive(:subscribed_business_agent_licenses).and_return(0)
      allow(executing_account).to receive(:subscribed_sandbox_licenses).and_return(0)
      allow(executing_account).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow(executing_account).to receive(:features_included?).and_return(false)
      allow(executing_account).to receive(:subscription).and_return(Account.current.subscription)
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, { subscription_plan_id: 17, asset_size: 100 })
      expect(result).to match('<li>Agents:')
      expect(result).to match('Plan: Freshservice for Business Teams Pro')
      expect(result).not_to match('Assets:')
    end

    it 'raise ticket for non-esm cloud account with plan_id params' do
      executing_account = ExecutingAccount.new
      allow(mock_instance).to receive(:executing_account).and_return(executing_account)
      allow(executing_account).to receive(:ws_sandbox?).and_return(true)
      allow(executing_account).to receive(:esm_cloud_type?).and_return(false)
      allow(executing_account).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow(executing_account).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow(executing_account).to receive(:subscribed_business_agent_licenses).and_return(0)
      allow(executing_account).to receive(:subscribed_sandbox_licenses).and_return(0)
      allow(executing_account).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow(executing_account).to receive(:features_included?).and_return(false)
      allow(executing_account).to receive(:subscription).and_return(Account.current.subscription)
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, { subscription_plan_id: 14, asset_size: 100 })
      expect(result).to match('<li>IT Agents:')
      expect(result).to match('Plan: Enterprise')
      expect(result).to match('Assets:')
    end

    it 'raise ticket for downgrade msps account on core plan' do
      @account.subscription.subscription_plan_id = SubscriptionPlan.find_by(name: 'Core')&.id
      @account.subscription.save(validate: false)
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(@account.subscription)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content)
      expect(result).to match(/IT Agents/)
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, {sandbox: 10, copilot: 10})
      expect(result).to match(/Monthly revenue:/)
      expect(result).to match(/Available Credits/)
    end

    it 'raise ticket for cancel msps account on core plan' do
      @account.subscription.subscription_plan_id = SubscriptionPlan.find_by(name: 'Core')&.id
      @account.subscription.save(validate: false)
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(@account.subscription)
      allow_any_instance_of(ExecutingAccount).to receive(:mode).and_return('msp')
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      result = mock_instance.safe_send(:fd_tkt_desc_content, {sandbox: 10, copilot: 10})
      expect(result).to match(/Subscription details are/)
      expect(result).to match(/The Freshservice for MSPs account will be cancelled/)
    end

    it 'raise ticket for cancel msps account on core plan with agent limit' do
      @account.subscription.subscription_plan_id = SubscriptionPlan.find_by(name: 'Core')&.id
      @account.subscription.save(validate: false)
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(@account.subscription)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, {sandbox: 10, agent_limit: 10})
      expect(result).to match(/Domain: localhost.freshservice.com/)
      expect(result).to match(/This change will come into effect on/)
      @account.subscription.subscription_plan_id = SubscriptionPlan.find_by(name: 'Enterprise')&.id
      @account.subscription.save(validate: false)
    end

    it 'raise ticket for cancel msps account on enterprise plan with agent limit and cancellation reason' do
      @account.subscription.subscription_plan_id = SubscriptionPlan.find_by(name: 'Enterprise')&.id
      @account.subscription.save(validate: false)
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(@account.subscription)
      allow(mock_instance).to receive(:executing_account).and_return(@account)
      result = mock_instance.safe_send(:fd_tkt_desc_content, {sandbox: 10, agent_limit: 10, reason_name: 'Business Reasons', reason_text: 'Business Reason text'})
      expect(result).to match(/Time of Cancellation/)
      expect(result).to match(/Account Name:/)
    end

    it 'raise ticket for cancel msps account on enterprise plan with agent limit' do
      @account.subscription.subscription_plan_id = SubscriptionPlan.find_by(name: 'Enterprise')&.id
      @account.subscription.save(validate: false)
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(@account.subscription)
      allow(mock_instance).to receive(:executing_account).and_return(@account)
      result = mock_instance.safe_send(:fd_tkt_desc_content, {sandbox: 10, agent_limit: 10})
      expect(result).to match(/Time of Cancellation/)
      expect(result).to match(/Account Name:/)
    end

    it 'raise ticket for downgrade itsm account' do
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(Account.current.subscription)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, {business_agents: 10})
      expect(result).to match("IT Agents:")
    end

    it 'raise ticket for downgrade itsm account and not allowed to add esm addon' do
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(Account.current.subscription)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, {business_agents: 10})
      expect(result).to match("Agents:")
    end

    it 'raise ticket for downgrade esm to itsm account starter plan' do
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(false)
      @account.subscription.plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]
      @account.subscription.save(validate: false)
      @account.clear_subscription_from_cache
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(@account.subscription)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, {subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter]})
      expect(result).to match('<li>IT Agents:')
    end

    it 'raise ticket for downgrade esm to itsm account enterprise plan' do
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(true)
      @account.subscription.plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]
      @account.subscription.save(validate: false)
      @account.clear_subscription_from_cache
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(@account.subscription)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, {asset_size: 100, requester_pm_total_licenses: 10, subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]})
      expect(result).to match('<li>IT Agents:')
    end
  end

  describe 'Interstellar cases' do
    it 'should push cancel account update ' do
      allow(Rails.env).to receive(:production?).and_return(true)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
      allow_any_instance_of(ExecutingAccount).to receive(:is_prod?).and_return(true)
      mock_instance.safe_send(:update_crm)
      expect { Interstellar::SubscriptionEventsWorker.perform_async({}) }.not_to raise_error
    end
  end

  describe 'raise ticket for downgrade esm account TC-61807592' do
    let(:downgrade_params) { { sandbox: 10, copilot: 10, fsitim: 1 } }

    before do
      allow_any_instance_of(ExecutingAccount).to receive(:ws_sandbox?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:esm_cloud_type?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:allowed_to_add_esm_addon?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:full_domain).and_return("localhost.freshservice.com")
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_business_agent_licenses).and_return(2)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_sandbox_licenses).and_return(1)
      allow_any_instance_of(ExecutingAccount).to receive(:subscribed_freddy_addon_licenses).and_return(10)
      allow_any_instance_of(ExecutingAccount).to receive(:features_included?).and_return(false)
      allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(Account.current.subscription)
      allow_any_instance_of(ExecutingAccount).to receive(:fsitim_addon_enabled?).and_return(true)
      allow_any_instance_of(ExecutingAccount).to receive(:itam_powered_from_device42?).and_return(true)
      allow(mock_instance).to receive(:executing_account).and_return(ExecutingAccount.new)
    end

    context 'with D42 addons' do
      before do
        allow_any_instance_of(ExecutingAccount).to receive(:fsitim_addon).and_return({ quantity: 2 })
      end

      it 'shows ticket content for ITSM' do
        result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, downgrade_params)
        expect(result).to match('Freshservice ITAM:')
      end
    end

    context 'without D42 addons' do
      before do
        allow_any_instance_of(ExecutingAccount).to receive(:fsitim_addon).and_return({})
      end

      context 'trial status' do
        it 'shows ticket content with Enterprise plan message' do
          result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, downgrade_params)
          expect(result).to match('Freshservice ITAM: Enterprise plan with 100 free asset units')
        end
      end

      context 'active status' do
        before do
          Account.current.subscription.update_column(:state, 'active')
          Account.current.clear_subscription_from_cache
          allow_any_instance_of(ExecutingAccount).to receive(:subscription).and_return(Account.current.subscription.reload)
        end

        it 'shows ticket content with Growth plan message' do
          result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, downgrade_params)
          expect(result).to match('Freshservice ITAM: Growth plan with 100 free asset units')
        end

        it 'should not shows ticket Freshservice IT Asset Management plan message for starter plan' do
          subscription = Account.current.subscription
          subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter]
          subscription.state = 'active'
          subscription.save
          Account.current.clear_subscription_from_cache
          result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, downgrade_params)
          expect(result).not_to match('/Freshservice ITAM/')
          expect(result).to match(/Freshservice Plan:/)
        end

        it 'should not shows ticket Freshservice ITIM plan message for scheduled downgrade to starter plan' do
          subscription = Account.current.subscription
          subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter]
          subscription.state = 'active'
          subscription.save
          Account.current.clear_subscription_from_cache
          downgrade_params = { subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter], sandbox: 10, copilot: 10, fsitim: 0 }
          result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, downgrade_params)
          expect(result).not_to match('/Freshservice ITAM/')
        end

        it 'should shows ticket Freshservice ITIM plan message for scheduled downgrade to growth plan' do
          allow_any_instance_of(ExecutingAccount).to receive(:fsitim_addon).and_return({fsitim: 10})
          subscription = Account.current.subscription
          subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
          subscription.state = 'active'
          subscription.save
          Account.current.clear_subscription_from_cache
          downgrade_params = { subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth], sandbox: 10, copilot: 10, fsitim: 1, fsitim_plan_name: 'pro' }
          result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, downgrade_params)
          expect(result).not_to match('/Freshservice ITAM/')
        end

        it 'should not shows ticket Freshservice ITIM plan message for scheduled downgrade to growth plan with ' do
          allow_any_instance_of(ExecutingAccount).to receive(:fsitim_addon).and_return({fsitim: 10})
          subscription = Account.current.subscription
          subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
          subscription.state = 'active'
          subscription.save
          Account.current.clear_subscription_from_cache
          downgrade_params = { subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth], sandbox: 10, copilot: 10 }
          result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, downgrade_params)
          expect(result).not_to match('/Freshservice ITAM/')
        end

        it 'should shows ticket Freshservice ITIM plan message for scheduled downgrade to growth plan' do
          allow_any_instance_of(ExecutingAccount).to receive(:fsitim_addon).and_return({fsitim: 10})
          subscription = Account.current.subscription
          subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
          subscription.state = 'active'
          subscription.save
          Account.current.clear_subscription_from_cache
          downgrade_params = { subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter], sandbox: 10, copilot: 10, fsitim: 0}
          result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, downgrade_params)
          expect(result).not_to match('/Freshservice ITAM/')
        end

        it 'should shows freshservice plan in d42 enabled' do
          subscription = Account.current.subscription
          subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
          subscription.state = 'active'
          subscription.save
          Account.current.clear_subscription_from_cache
          downgrade_params = { subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth], sandbox: 10, copilot: 10, fsitim: 1}
          result = mock_instance.safe_send(:fd_downgrade_req_tkt_desc_content, downgrade_params)
          expect(result).to match(/Freshservice Plan/)
        end
      end
    end
  end
end
