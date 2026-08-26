# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Billing::Events::SubscriptionChangesScheduled do

  let(:subscription_changes) { Billing::Events::SubscriptionChangesScheduled }

  describe "schedule subscription changes - " do

    after(:each) do
      @account.destroy_scheduled_subscription
    end

    it "should construct config on retrieving scheduled upgrade" do
      # upgrade in plan/agent quantity/asset/requester pm licenses
      agent_limit = 4
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      allow_any_instance_of(Account).to receive(:active?).and_return(true)
      url = "https://int.ubx.freshworks360.io/subscriptions/#{@account.subscription.ubx_subscription_id}/retrieve_with_scheduled_changes"
      scheduled_changes = stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object({plan_quantity: agent_limit}).to_json, headers: {'Content-Type' => 'application/json'})
      content = ubx_subscription_object
      event = subscription_changes.new(content, {})
      event.pre_process
      allow(event).to receive(:downgrade?).and_return(false)
      event.execute
      event.post_process
      @account.account_additional_settings_from_cache.additional_settings[Ubx::Constants::SUB_CHANGES_SCHEDULED].should eql(true)
      ::Config.scheduled_subscription_config[:request_type].should eql(Ubx::Constants::SUBSCRIPTION_CHANGES)
      expect(agent_limit).to be_eql(JSON.parse(scheduled_changes.response.body)['subscription'].dig('plan_quantity'))
      @account.subscription_changes_request[:agent_limit].should eql(agent_limit)
    end

    it "should construct config on retrieving scheduled downgrade" do
      plan = SubscriptionPlan.find_by(name: 'Pro')
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      allow_any_instance_of(Account).to receive(:active?).and_return(true)
      url = "https://int.ubx.freshworks360.io/subscriptions/#{@account.subscription.ubx_subscription_id}/retrieve_with_scheduled_changes"
      allow_any_instance_of(Subscription).to receive(:plan_id).and_return(plan.id)
      allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(0)
      allow_any_instance_of(Subscription).to receive(:asset_size).and_return(0)
      allow_any_instance_of(Subscription).to receive(:requester_pm_total_licenses).and_return(5)
      allow_any_instance_of(Subscription).to receive(:subscribed_business_agent_licenses).and_return(5)
      allow_any_instance_of(Account).to receive(:allowed_to_add_esm_addon?).and_return(true)
      stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object({plan_id: 'pro_monthly', plan_quantity: 1}).to_json, headers: {'Content-Type' => 'application/json'})
      content = ubx_subscription_object
      event = subscription_changes.new(content, {})
      event.pre_process
      stub_request(:post, "#{AppConfig['freshservice_churn'][Rails.env]['portal_url']}#{AccountCancelMethods::FD_TICKETS_URL}").with(body: /.*/,
                    headers: {'Accept' => 'application/json', 'Authorization' => /.*/, 'User-Agent' => 'Freshdesk'}).to_return(status: 201, body: {}.to_json, headers: {})
      event.execute
      BaseRedis.remove_key(Itil::RedisKeys::SKIP_SUBSCRIPTION_SCHEDULE_EMAIL % {account_id: @account.id})
      expect_any_instance_of(AccountCancelMethods).to receive(:create_fd_churn_ticket).and_return(true)
      event.post_process
      @account.account_additional_settings_from_cache.additional_settings[Ubx::Constants::SUB_CHANGES_SCHEDULED].should eql(true)
      @account.subscription_changes_request[:request_type].should eql(Ubx::Constants::SUBSCRIPTION_CHANGES)
      @account.subscription_changes_request[:subscription_plan_id].should eql(plan.id)
    end

    it "should construct config on retrieving scheduled downgrade for businessteam pro" do
      plan = SubscriptionPlan.find_by(name: 'BusinessTeamPro')
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      allow_any_instance_of(Account).to receive(:active?).and_return(true)
      url = "https://int.ubx.freshworks360.io/subscriptions/#{@account.subscription.ubx_subscription_id}/retrieve_with_scheduled_changes"
      allow_any_instance_of(Subscription).to receive(:plan_id).and_return(plan.id)
      allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(0)
      allow_any_instance_of(Subscription).to receive(:asset_size).and_return(0)
      allow_any_instance_of(Subscription).to receive(:requester_pm_total_licenses).and_return(5)
      allow_any_instance_of(Subscription).to receive(:subscribed_business_agent_licenses).and_return(5)
      allow_any_instance_of(Account).to receive(:allowed_to_add_esm_addon?).and_return(true)
      stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object({plan_id: 'businessteam_pro_usd_monthly', plan_quantity: 1}).to_json, headers: {'Content-Type' => 'application/json'})
      content = ubx_subscription_object
      event = subscription_changes.new(content, {})
      event.pre_process
      stub_request(:post, "#{AppConfig['freshservice_churn'][Rails.env]['portal_url']}#{AccountCancelMethods::FD_TICKETS_URL}").with(body: /.*/,
                    headers: {'Accept' => 'application/json', 'Authorization' => /.*/, 'User-Agent' => 'Freshdesk'}).to_return(status: 201, body: {}.to_json, headers: {})
      event.execute
      BaseRedis.remove_key(Itil::RedisKeys::SKIP_SUBSCRIPTION_SCHEDULE_EMAIL % {account_id: @account.id})
      expect_any_instance_of(AccountCancelMethods).to receive(:create_fd_churn_ticket).and_return(true)
      event.post_process
      @account.account_additional_settings_from_cache.additional_settings[Ubx::Constants::SUB_CHANGES_SCHEDULED].should eql(true)
      @account.subscription_changes_request[:request_type].should eql(Ubx::Constants::SUBSCRIPTION_CHANGES)
      @account.subscription_changes_request[:subscription_plan_id].should eql(plan.id)
    end

    it "should not send create_fd_churn_ticket during construct config on retrieving scheduled downgrade" do
      plan = SubscriptionPlan.find_by(name: 'Pro')
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      allow_any_instance_of(Account).to receive(:active?).and_return(true)
      url = "https://int.ubx.freshworks360.io/subscriptions/#{@account.subscription.ubx_subscription_id}/retrieve_with_scheduled_changes"
      allow_any_instance_of(Subscription).to receive(:plan_id).and_return(plan.id)
      allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(0)
      allow_any_instance_of(Subscription).to receive(:asset_size).and_return(0)
      allow_any_instance_of(Subscription).to receive(:requester_pm_total_licenses).and_return(5)
      allow_any_instance_of(Subscription).to receive(:subscribed_business_agent_licenses).and_return(5)
      allow_any_instance_of(Account).to receive(:allowed_to_add_esm_addon?).and_return(true)
      stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object({plan_id: 'pro_monthly', plan_quantity: 1}).to_json, headers: {'Content-Type' => 'application/json'})
      content = ubx_subscription_object
      event = subscription_changes.new(content, {})
      event.pre_process
      stub_request(:post, "#{AppConfig['freshservice_churn'][Rails.env]['portal_url']}#{AccountCancelMethods::FD_TICKETS_URL}").with(body: /.*/,
                    headers: {'Accept' => 'application/json', 'Authorization' => /.*/, 'User-Agent' => 'Freshdesk'}).to_return(status: 201, body: {}.to_json, headers: {})
      event.execute
      BaseRedis.set_key(Itil::RedisKeys::SKIP_SUBSCRIPTION_SCHEDULE_EMAIL % {account_id: @account.id}, true)
      expect_any_instance_of(AccountCancelMethods).to_not receive(:create_fd_churn_ticket)
      event.post_process
      BaseRedis.remove_key(Itil::RedisKeys::SKIP_SUBSCRIPTION_SCHEDULE_EMAIL % {account_id: @account.id})
      @account.account_additional_settings_from_cache.additional_settings[Ubx::Constants::SUB_CHANGES_SCHEDULED].should eql(true)
      @account.subscription_changes_request[:request_type].should eql(Ubx::Constants::SUBSCRIPTION_CHANGES)
      @account.subscription_changes_request[:subscription_plan_id].should eql(plan.id)
    end

    it "should not send addon scheduled to sandbox" do
      plan = SubscriptionPlan.find_by(name: 'Pro')
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      allow_any_instance_of(Account).to receive(:active?).and_return(true)
      url = "https://int.ubx.freshworks360.io/subscriptions/#{@account.subscription.ubx_subscription_id}/retrieve_with_scheduled_changes"
      allow_any_instance_of(Subscription).to receive(:plan_id).and_return(plan.id)
      allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(0)
      allow_any_instance_of(Subscription).to receive(:asset_size).and_return(0)
      allow_any_instance_of(Subscription).to receive(:requester_pm_total_licenses).and_return(5)
      allow_any_instance_of(Subscription).to receive(:subscribed_business_agent_licenses).and_return(5)
      allow_any_instance_of(Account).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:addons_from_cache).and_return({freddy_copilot: {id: 'Freddy Copilot', quantity: 1, unit_price: 30}})
      @account.subscription.addons = [Subscription::Addon.find_by(name: 'Freddy Copilot')]
      stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object({plan_id: 'enterprise_monthly', plan_quantity: 1, addons: [{id: "freshservice_sandbox_usd_yearly", quantity: 2, unit_price: 200}]}).to_json, headers: {'Content-Type' => 'application/json'})
      content = ubx_subscription_object
      event = subscription_changes.new(content, {type: :SUBSCRIPTION_CHANGES_SCHEDULED})
      expect(Billing::Handler::Addons::Sandbox).not_to receive(:call)
      event.execute
      event.adhoc_event_callback
    end

    it "should send addon scheduled to sandbox" do
      plan = SubscriptionPlan.find_by(name: 'Pro')
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      allow_any_instance_of(Account).to receive(:active?).and_return(true)
      url = "https://int.ubx.freshworks360.io/subscriptions/#{@account.subscription.ubx_subscription_id}/retrieve_with_scheduled_changes"
      allow_any_instance_of(Subscription).to receive(:plan_id).and_return(plan.id)
      allow_any_instance_of(Subscription).to receive(:agent_limit).and_return(0)
      allow_any_instance_of(Subscription).to receive(:asset_size).and_return(0)
      allow_any_instance_of(Subscription).to receive(:requester_pm_total_licenses).and_return(5)
      allow_any_instance_of(Subscription).to receive(:subscribed_business_agent_licenses).and_return(5)
      allow_any_instance_of(Subscription).to receive(:sandbox).and_return(2)
      allow_any_instance_of(Account).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:addons_from_cache).and_return({sandbox: {id: 'sandbox', quantity: 1, unit_price: 200}})
      @account.subscription.addons = [Subscription::Addon.find_by(name: "Sandbox")]
      @account.subscription.save
      stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object({plan_id: 'enterprise_monthly', plan_quantity: 1, addons: [{id: "freshservice_sandbox_usd_yearly", quantity: 2, unit_price: 200}]}).to_json, headers: {'Content-Type' => 'application/json'})
      content = ubx_subscription_object
      event = subscription_changes.new(content, {type: :SUBSCRIPTION_CHANGES_SCHEDULED})
      expect(Billing::Handler::Addons::Sandbox).to receive(:call)
      event.execute
      event.adhoc_event_callback
    end

    context "addon scheduled to fsitim" do
      let(:ubx_subscription_id) { Faker::Number.number(digits: 18) }
      let(:url) { "https://int.ubx.freshworks360.io/subscriptions/#{@account.subscription.ubx_subscription_id}/retrieve_with_scheduled_changes" }

      before do
        allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
        allow_any_instance_of(Account).to receive(:active?).and_return(true)
      end

      it "sends addon scheduled to fsitim and enables the banner" do
        @account.subscription.addons = [Subscription::Addon.find_by(name: "Freshservice IT Infra Mgmt Growth")]
        @account.subscription.save
        stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object({plan_id: 'enterprise_monthly', plan_quantity: 1, addons: [{id: "fsitim_pro_usd_monthly", quantity: 2, unit_price: 200}]}).to_json, headers: {'Content-Type' => 'application/json'})
        content = ubx_subscription_object
        event = subscription_changes.new(content, {type: :SUBSCRIPTION_CHANGES_SCHEDULED})
        event.execute
        expect(::Config.scheduled_subscription).to be_truthy
        @account.clear_account_additional_settings_from_cache
        expect(@account.account_additional_settings_from_cache.additional_settings[:sub_changes_scheduled]).to be_truthy
      end

      it "sends addon scheduled to fsitim and enables the banner without scheduled changes" do
        @account.subscription.addons = [Subscription::Addon.find_by(name: "Freshservice IT Infra Mgmt Growth")]
        @account.subscription.save
        stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object({}).to_json, headers: {'Content-Type' => 'application/json'})
        content = ubx_subscription_object
        event = subscription_changes.new(content, {type: :SUBSCRIPTION_CHANGES_SCHEDULED})
        event.execute
        expect(::Config.scheduled_subscription).to be_truthy
        @account.clear_account_additional_settings_from_cache
        expect(@account.account_additional_settings_from_cache.additional_settings[:sub_changes_scheduled]).to be_truthy
      end
    end
  end
end
