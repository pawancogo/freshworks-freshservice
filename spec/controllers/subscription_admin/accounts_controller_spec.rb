# frozen_string_literal: true
require 'spec_helper'

describe SubscriptionAdmin::AccountsController do
  setup :activate_authlogic

  before(:each) do
    @request.host = "#{AppConfig[:admin_subdomain]}.#{AppConfig[:base_domain][Rails.env]}"
    @request.env['HTTPS'] = 'on'
    login_admin_user
    allow_any_instance_of(AdminUser).to receive(:has_role?).and_return(true)
    subscription = @account.subscription
    subscription.set_billing_params('USD')
    subscription.save
    account.make_current
  end

  context 'UBX Cases' do
    def ubx_response(success = true)
      response = OpenStruct.new
      response.body = "{\"success\": #{success}, \"subscription\": {} #{success ? '' : ",\"message\": \"Failed due to some reasons.\""}}"
      response.code = success ? 200 : 400
      response
    end

    it 'should switch currency to new currency through ubx' do
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(ubx_response)
      post :switch_currency, params: { id: @account.id, currency: 'EUR' }
      expect(flash[:notice]).to match('Currency Migration Successful')
      expect(@account.subscription.reload.currency_name).to be_eql('EUR')
    end

    it 'should not switch currency in case of error through ubx' do
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(ubx_response(false))
      post :switch_currency, params: { id: @account.id, currency: 'EUR' }
      expect(flash[:notice]).to match('Failed due to some reasons.')
      expect(@account.subscription.reload.currency_name).to be_eql('USD')
    end

    it 'should switch currency in case of addon not found CB from ubx' do
      subscription_hash = OpenStruct.new('code': 200)
      subscription_hash.body = {'subscription':{'billing_period':1, 'plan_free_quantity':0, 'failed_addons':[{'id': 'itil_modules_v3', 'quantity':1, 'failure_code': 'ADDON_NOT_FOUND_FOR_NEW_CURRENCY'}]}}.to_json
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(subscription_hash)
      post :switch_currency, params: { id: @account.id, currency: 'EUR' }
      expect(flash[:notice]).to match('Addon(s) not found in new currency(EUR):itil_modules_v3')
      expect(@account.subscription.reload.currency_name).to be_eql('EUR')
    end

    it 'should switch currency in case of group_id is missing in CB from ubx' do
      subscription_hash = OpenStruct.new('code': 200)
      subscription_hash.body = {'subscription':{'billing_period':1, 'currency_code': 'EUR', 'plan_free_quantity':0, 'failed_addons': [{'id': 'itil_modules_v3', 'quantity':1, 'failure_code': 'ADDON_GROUP_ID_NOT_FOUND'}]}}.to_json
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(subscription_hash)
      post :switch_currency, params: { id: @account.id, currency: 'EUR' }
      expect(@account.subscription.reload.currency_name).to be_present
    end

    it 'should set customer id and ubx subscription id to nil after successfull currency migration' do
      subscription = @account.subscription
      subscription.attributes = {customer_id: Faker::Number.number(digits: 10), ubx_subscription_id: Faker::Number.number(digits: 10)}
      subscription.save(validate: false)
      allow(Billing::Service::SubscriptionService).to receive(:switch_currency).and_return(ubx_response)
      post :switch_currency, params: { id: @account.id, currency: 'EUR' }
      expect(flash[:notice]).to match('Currency Migration Successful')
      expect(subscription.reload.currency_name).to be_eql('EUR')
      expect(subscription.customer_id).to be(nil)
      expect(subscription.ubx_subscription_id).to be(nil)
    end
  end

  describe 'add day pass action for accounts controller' do

    it 'should be success only if 0 < day pass count > 500' do
      allow_any_instance_of(AdminControllerMethods).to receive(:check_user_previlege).and_return(true)
      allow(@controller).to receive(:current_user).and_return(@account.users.first)
      post :add_day_passes, params: { id: @account.id, passes_count: 2 }
      last_day_pass_purchase = @account.day_pass_purchases.last
      expect(last_day_pass_purchase.status).to be_eql(DayPassPurchase::STATUS[:success])
    end

    it 'should be success if current user is nil' do
      allow_any_instance_of(AdminControllerMethods).to receive(:check_user_previlege).and_return(true)
      allow(@controller).to receive(:current_user).and_return(nil)
      post :add_day_passes, params: { id: @account.id, passes_count: 2 }
      last_day_pass_purchase = @account.day_pass_purchases.last
      expect(last_day_pass_purchase.status).to be_eql(DayPassPurchase::STATUS[:success])
      expect(last_day_pass_purchase.performed_by).to be_eql(@account.system_user_from_cache.id)
    end

    it 'should be failed when value is non numeric' do
      allow_any_instance_of(AdminControllerMethods).to receive(:check_user_previlege).and_return(true)
      allow(@controller).to receive(:current_user).and_return(@account.users.first)
      post :add_day_passes, params: { id: @account.id, passes_count: 'a' }
      last_day_pass_purchase = @account.day_pass_purchases.last
      expect(last_day_pass_purchase.status).to be_eql(DayPassPurchase::STATUS[:failure])
      expect(last_day_pass_purchase.status_message).to be_eql('At least 1 day pass should be added')
    end

    it 'should be failed when value is more than 500' do
      allow_any_instance_of(AdminControllerMethods).to receive(:check_user_previlege).and_return(true)
      allow(@controller).to receive(:current_user).and_return(nil)
      post :add_day_passes, params: { id: @account.id, passes_count: 600 }
      last_day_pass_purchase = @account.day_pass_purchases.last
      expect(last_day_pass_purchase.status).to be_eql(DayPassPurchase::STATUS[:failure])
      expect(last_day_pass_purchase.status_message).to be_eql("More than #{Fdadmin::AccountsControllerMethods::MAX_DAY_PASSES} day passes cannot be added at a time")
    end
  end
end
