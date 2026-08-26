require_relative '../../spec_helper'
require_relative("../../../spec/support/ubx_events_helper.rb")
require 'spec_helper'
module Billing
  RSpec.describe UbxController, type: :controller, v2_controller: true do
    routes { Billing::Engine.routes }
    include(UbxEventsHelper)
    include(Billing::UbxValidationHelper)
    def wrap_cname(params = {})
      { :ubx => params }
    end

    before(:each)do
      setup
      common_setup
    end
    def common_setup
      @controller.request.env["HTTP_AUTHORIZATION"] = ActionController::HttpAuthentication::Basic.encode_credentials(AppConfig[:billing_subdomain][:username], AppConfig[:billing_subdomain][:password])
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    end
    it("wrong basic auth") do
      @controller.request.env["HTTP_AUTHORIZATION"] = Faker::Lorem.characters(number: 15)
      post(:process_event, construct_params({}))
      assert_response(401)
    end
    it("unauthorized event type") do
      post(:process_event, construct_params(:type => Faker::Lorem.characters(number: 10)))
      assert_response(202)
    end
    it("account with correct event type in param") do
      begin
        (allow_any_instance_of(Billing::UbxController).to(receive(:retrieve_fs_account_id).and_return(Account.current.id))
        allow_any_instance_of(Billing::UbxController).to(receive(:currency_check?).and_return(true))
        params = process_event_response
        ::Ubx::Constants::UBX_WHITELISTED_EVENTS.each do |event|
          params["type"] = event
          post(:process_event, construct_params(params))
          assert_response(200)
        end)
      ensure

      end
    end
    it("with unsupported params") do
      post(:process_event, construct_params(:type => "SUBSCRIPTION_CHANGED"))
      assert_response(400)
      match_json(:description => "Validation failed", :errors => ([{ :field => "organisation_id", :message => "It should be of type Positive Integer", :code => "invalid_value" }, { :field => "payload", :message => "It should not be blank as this is a mandatory field", :code => "invalid_value" }, { :field => "content", :message => "It should not be blank as this is a mandatory field", :code => "invalid_value" }]))
    end
    it("with no account on fs side") do
      post(:process_event, construct_params(process_event_response(:account_id => Faker::Number.number(digits: 10))))
      assert_response(200)
    end
    it("accounts without org v2 enabled") do
      begin
        (allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(false))
        allow_any_instance_of(Billing::UbxController).to(receive(:retrieve_fs_account_id).and_return(Account.current.id))
        post(:process_event, construct_params(process_event_response))
        assert_response(200))
      ensure

      end
    end
    it("accounts with invalid curreny") do
      begin
        (allow_any_instance_of(Billing::UbxController).to(receive(:retrieve_fs_account_id).and_return(Account.current.id))
        post(:process_event, construct_params(process_event_response))
        assert_response(200))
      ensure

      end
    end
    it("accounts with proper params") do
      begin
        (allow_any_instance_of(Billing::UbxController).to(receive(:retrieve_fs_account_id).and_return(Account.current.id))
        allow_any_instance_of(Billing::UbxController).to(receive(:currency_check?).and_return(true))
        post(:process_event, construct_params(process_event_response))
        assert_response(200))
      ensure

      end
    end

    it('accounts with unified test site tenant_key') do
      allow_any_instance_of(Billing::UbxController).to(receive(:retrieve_fs_account_id).and_return(@account.id))
      @account.subscription.unified_billing_enabled = true
      @account.subscription.save
      params = construct_params(process_event_response({tenant_key: 'test-site'}))
      params[:params].delete('subdomain')
      post(:process_event, params)
      assert_response(200)
    end

    it 'update cb2.0 plan_id update on process event' do
      stub_valid_customer_request
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
      allow(Billing::UbxController).to receive(:retrieve_fs_account_id).and_return(@account.id)
      params = construct_params(process_event_response(plan_id: 'freshservice_pro_usd_monthly'))
      params[:params].delete('subdomain')
      post(:process_event, params)
      assert_response(200)
    end

    it 'update cb2.0 plan_id update with different product name on process event' do
      stub_valid_customer_request
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
      allow(Billing::UbxController).to receive(:retrieve_fs_account_id).and_return(@account.id)
      params = construct_params(process_event_response(plan_id: 'businessteam_pro_usd_halfyearly'))
      params[:params].delete('subdomain')
      post(:process_event, params)
      assert_response(200)
    end

    it('esm to itsm subscription change') do
      begin
        (
          allow_any_instance_of(Billing::UbxController).to(receive(:retrieve_fs_account_id).and_return(Account.current.id))
          allow_any_instance_of(Billing::UbxController).to(receive(:currency_check?).and_return(true))
          ::Subscription::CloudTypes.set_current_as(:esm)
          post(:process_event, construct_params(process_event_response))
          assert_response(200)
        )
      ensure

      end
    end

    it("accounts with customer events no account") do
      begin
        (allow_any_instance_of(Billing::UbxController).to(receive(:retrieve_fs_account_id).and_return(Account.current.id))
        allow_any_instance_of(Billing::UbxController).to(receive(:currency_check?).and_return(true))
        post(:process_event, construct_params(process_event_response(:type => "CUSTOMER_CHANGED")))
        assert_response(200))
      ensure

      end
    end
    it("accounts with customer events without matching customer id") do
      begin
        (allow_any_instance_of(Billing::UbxController).to(receive(:retrieve_fs_account_id).and_return(Account.current.id))
        allow_any_instance_of(Billing::UbxController).to(receive(:currency_check?).and_return(true))
        allow_any_instance_of(Billing::UbxController).to(receive(:fs_account_ids).and_return([Account.current.id]))
        post(:process_event, construct_params(process_event_response(:type => "CUSTOMER_CHANGED")))
        assert_response(200))
      ensure


      end
    end
    it("accounts with customer events with matching customer id") do
      stub_valid_customer_request
      post(:process_event, construct_params(process_event_response(:type => "CUSTOMER_CHANGED")))
      assert_response(200)
    end

    it('set current account') do
      stub_valid_customer_request
      allow(Account).to receive(:current).and_return(@account)
      post(:process_event, construct_params(process_event_response(type: 'CUSTOMER_CHANGED')))
      assert_response(200)
    end

    it 'should re-enqueue subscription create job again send failure email' do
      stub_valid_customer_request
      allow(Billing::UbxController).to receive(:retrieve_fs_account_id).and_return(@account.id)
      expect(SidekiqWorker).to receive(:enqueue).with(Billing::FreshPipeSubscriptionCreate, any_args)

      post :create_subscription_failure, params: {'ubx_response': {'error_message': {'error_param': 'customer[first_name]'}.to_json}, 'event_payload': {'customer[last_name]': 'Singh', 'customer[email]': 'sample@test.com', 'customer[first_name]': 'Amarjeetfsjdhfhsjdfjhsfjskfhsfhjksjd,fjksfkjfsdfks,fkjsdifubsklflksjdifwdsfshdgsdfskjdufytasdkiuysagfdguisydf', 'customer[company]': 'hic1-737922100140044447'}}
    end

    it 'should not enqueue subscription create job when not cutomer details are correct' do
      stub_valid_customer_request
      allow(Billing::UbxController).to receive(:retrieve_fs_account_id).and_return(@account.id)
      expect(SidekiqWorker).not_to receive(:enqueue).with(Billing::FreshPipeSubscriptionCreate, any_args)
      post(:create_subscription_failure, params: {'ubx_response': {'error_message': {'error_param': 'customer[vat_number]'}.to_json }, 'event_payload': {'customer[last_name]': 'Singh', 'customer[email]': 'sample@test.com', 'customer[first_name]': 'Amarjeet', 'customer[company]': 'hic1-737922100140044447' }})
    end

    it 'should enqueue subscription create job when email incorrect' do
      stub_valid_customer_request
      allow_any_instance_of(Account).to receive(:current).and_return(@account)
      allow(Billing::UbxController).to receive(:retrieve_fs_account_id).and_return(@account.id)
      expect(SidekiqWorker).to receive(:enqueue).at_least(:once)
      post(:create_subscription_failure, params: {'ubx_response': {'error_message': {'error_param': 'email'}.to_json }, 'event_payload': {'customer[last_name]': 'Singhdfsdfjfs09874323456789sdlkfjhcxcfvghjyzsxdfghjkjhgfdsdfghjkjhgfdsdfghj098765432', 'customer[email]': 'sample@test.com', 'customer[first_name]': 'Amarjeet', 'customer[company]': 'hic1-737922100140044447' }})
    end

    it("basic auth for subscription failure") do
      @controller.request.env["HTTP_AUTHORIZATION"] = Faker::Lorem.characters(number: 15)
      post(:create_subscription_failure, construct_params({}))
      assert_response(401)
    end
    it("basic auth violation") do
      @controller.request.env["HTTP_AUTHORIZATION"] = Faker::Lorem.characters(number: 15)
      post(:notify_invoice_migrated, construct_params({}))
      assert_response(401)
    end
    it("notify invoice migrated") do
      begin
        allow(Rails.logger).to receive(:tagged).and_call_original
        allow(Rails.logger).to receive(:info).and_call_original

        post(:notify_invoice_migrated, construct_params(:external_account_id => @account.id))

        expect(Rails.logger).to have_received(:tagged).with("NOTIFIED INVOICE MIGRATION #{@account.id}")
        expect(Rails.logger).to have_received(:info).with("invoice migration for account #{@account.id} is completed")
        key = BaseRedis.get_key((Itil::RedisKeys::UBX_MIGRATION_STATUS % { :account_id => @account.id })).to_i
        expect(::Subscription::UBX_MIGRATION_STATUSES[:invoice_migrated]).to(eq(key))
        assert_response(200)
      ensure
        BaseRedis.remove_key(Itil::RedisKeys::UBX_MIGRATION_STATUS)
      end
    end

    private
    def stub_valid_customer_request
      allow_any_instance_of(Billing::UbxController).to receive(:retrieve_fs_account_id).and_return(Account.current.id)
      allow_any_instance_of(Billing::UbxController).to receive(:currency_check?).and_return(true)
      allow_any_instance_of(Billing::UbxController).to receive(:match_customer_id?).and_return(true)
      allow_any_instance_of(Billing::UbxController).to receive(:fs_account_ids).and_return([Account.current.id])
    end
  end
end
