# frozen_string_literal: true

require 'spec_helper'

describe SubscriptionAdmin::SubscriptionAnnouncementsController do
  setup :activate_authlogic

  before(:each) do
    @request.host = "#{AppConfig[:admin_subdomain]}.#{AppConfig[:base_domain][Rails.env]}"
    @request.env['HTTPS'] = 'on'
    login_admin_user
    @account = Account.last.make_current
    @account.reload
    @user = User.new()
    allow(Account).to receive(:current).and_return(@account)
    allow_any_instance_of(AdminUser).to receive(:has_role?).and_return(true)
    create_banner
  end

  def create_banner
    account = Account.first
    message = 'This is test message'
    @banner = FactoryBot.build(:subscription_announcement, message: message.to_json)
    @banner.criteria[:accountId] = [account.id]
    @banner.save!
  end

  after(:each) do
    Account.reset_current
  end

  describe '#csv_validation' do
    it 'should validate_request Positive' do
      put :update, params: { id: @banner.id,  subscription_announcement: {id: @banner.id, message: 'This is test', title: 'desc test',  type: 'info' , criteria: {type: 'Error'}}}
      expect(response.code&.to_i).to be_eql 200
    end

    it 'should validate_request Negative' do
      put :update, params: { id: @banner.id,  subscription_announcement: {id: @banner.id, message: 'This is test', title: 'desc test',  type: 'info' , criteria: {type: 'Success'}}}
      expect(response.code&.to_i).to be_eql 200
    end

  end

  describe 'banners from subscription_announcements table' do
    it 'should show banner only for Trial account state' do
      banner = Object.new.extend(Itil::Banner)
      allow(User).to(receive(:current).and_return(@user))
      allow(banner).to receive(:current_account).and_return(@account)
      @banner.message = {'en': 'This is for Trial account state segregation test'}.to_json
      @banner.criteria = { 'account_state' => ['trial'] }
      @banner.save!
      @account.subscription.state = Subscription::TRIAL
      @account.subscription.save
      output = banner.safe_send(:banner_from_subscription_table)
      expect(JSON.parse(output[0].to_json)['message']).to eq('This is for Trial account state segregation test')
      @account.subscription.state = Subscription::ACTIVE
      @account.subscription.save
      output = banner.safe_send(:banner_from_subscription_table)
      expect(output).to eq([])
    end

    it 'should show banner only for Active account state' do
      banner = Object.new.extend(Itil::Banner)
      allow(User).to(receive(:current).and_return(@user))
      allow(banner).to receive(:current_account).and_return(@account)
      @banner.message = {'en': 'This is for Active account state segregation test'}.to_json
      @banner.criteria = { 'account_state' => ['active'] }
      @banner.save!
      @account.subscription.state = Subscription::TRIAL
      @account.subscription.save
      output = banner.safe_send(:banner_from_subscription_table)
      expect(output).to eq([])
      @account.subscription.state = Subscription::ACTIVE
      @account.subscription.save
      output = banner.safe_send(:banner_from_subscription_table)
      expect(JSON.parse(output[0].to_json)['message']).to eq('This is for Active account state segregation test')
    end

    it 'should show banner for both Active & Trial account state' do
      banner = Object.new.extend(Itil::Banner)
      allow(User).to(receive(:current).and_return(@user))
      allow(banner).to receive(:current_account).and_return(@account)
      @banner.message = {'en': 'This is for both Active and Trial account state segregation test'}.to_json
      @banner.criteria = { 'account_state' => ['active', 'trial'] }
      @banner.save!
      @account.subscription.state = Subscription::TRIAL
      @account.subscription.save
      output = banner.safe_send(:banner_from_subscription_table)
      expect(JSON.parse(output[0].to_json)['message']).to eq('This is for both Active and Trial account state segregation test')
      @account.subscription.state = Subscription::ACTIVE
      @account.subscription.save
      output = banner.safe_send(:banner_from_subscription_table)
      expect(JSON.parse(output[0].to_json)['message']).to eq('This is for both Active and Trial account state segregation test')
    end
  end
end
