# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Integrations::FreshbooksController do
  setup :activate_authlogic

  before(:each) do
    login_admin
    @portal = @account.main_portal
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
  end

  describe 'hitting the controller actions without installing the app' do
    it 'should redirect to applications/index page on hitting edit action explicitly' do
      @account.installed_app_data(:freshbooks).destroy unless @account.installed_app_data(:freshbooks).nil?
      get :edit
      expect(response).to redirect_to '/integrations/applications'
      request.flash[:error].should eql I18n.t(:'integrations.freshbooks.message.no_app_found')
    end
  end

  describe '# GET new ' do
    it 'renders new freshbooks integration configuration page' do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      get :new
      response.should render_template 'integrations/applications/oauth_migration_settings_page'
      response.body.should =~ /install/
    end

    it 'should render error for invalid auth' do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow(controller).to receive(:render_freshbooks_settings).and_raise('Exception')
      get :new
      response.body =~ /Exception/
    end
  end

  describe 'Freshbooks actions (update, edit)' do
    before do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
      @account.installed_app_data(:freshbooks).destroy unless @account.installed_app_data(:freshbooks).blank?
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @fb_app = FactoryBot.build(:installed_application, 'application_id' => Integrations::Application.find_by(name: 'freshbooks').id, 'account_id' => @account.id, 'configs' => { inputs: fb_app_configs })
      @fb_app.save
    end

    it '# GET edit - renders edit freshbooks configuration page' do
      get :edit
      response.should render_template 'integrations/applications/oauth_migration_settings_page'
      response.body.should =~ /update/
    end

    it '# PUT update freshbooks app settings' do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
      put :update, params: { 'configs' => fb_app_configs('Latest Freshbooks App') }
      response.should redirect_to integrations_applications_url
      flash = I18n.t('flash.application.update.success')
      request.flash[:notice] =~ /#{flash}/
      @fb_app.reload
      @fb_app.configs_title.should eql 'Latest Freshbooks App'
    end
  end

  describe '# POST install' do
    it 'should install freshbooks' do
      stub_request(:get, 'https://api.freshbooks.com/auth/api/v1/users/me').with(
        headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummytoken',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
        }).to_return(status: 200, body: { 'response' => { 'business_memberships' => [ { 'business' => { 'account_id' => '6OKplk' } } ] } }.to_json, headers: {})
      redis_key.set_key
      post :install, params: { 'configs' => fb_app_configs }
      response.should redirect_to integrations_applications_url
      flash = I18n.t(:'flash.application.install.success')
      request.flash[:notice].should eql "#{flash}"
      @account.reload
      @account.installed_applications.with_name('freshbooks').should_not be_nil
    end

    it 'should fail to install freshbooks' do
      stub_request(:get, 'https://api.freshbooks.com/auth/api/v1/users/me').with(
        headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummytoken',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
        }).to_return(status: 200, body: { 'response' => { 'business_memberships' => [ { 'business' => { 'account_id' => 'pJBY8l' } } ] } }.to_json, headers: {})
      allow(controller).to receive(:retrive_tokens_from_redis).and_raise('Exception')
      post :install, params: { 'configs' => fb_app_configs }
      response.should redirect_to integrations_applications_url
      response.body =~ /Exception/
    end
  end

  describe 'Freshbooks migrate from v1 to v2' do
    before do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
      @account.installed_app_data(:freshbooks).destroy unless @account.installed_app_data(:freshbooks).blank?
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @fb_app = FactoryBot.build(:installed_application, 'application_id' => Integrations::Application.find_by(name: 'freshbooks').id, 'account_id' => @account.id, 'configs' => { inputs: fb_app_configs_v1 })
      @fb_app.save
      redis_key(true).set_key
    end

    it '# PUT update - freshbooks configuration page' do
      stub_request(:get, 'https://api.freshbooks.com/auth/api/v1/users/me').with(
        headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummytoken',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
        }).to_return(status: 200, body: { 'response' => { 'business_memberships' => [ { 'business' => { 'account_id' => '6OKplk' } } ] } }.to_json, headers: {})
      put :update, params: { 'configs' => fb_app_configs_v1('Latest Freshbooks App') }
      response.should redirect_to integrations_applications_url
      flash = I18n.t('flash.application.update.success')
      request.flash[:notice] =~ /#{flash}/
    end

    it '# PUT error while update freshbooks app settings' do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
      allow(controller).to receive(:sanitize_params).and_raise('Exception')
      put :update, params: { 'configs' => fb_app_configs('Latest Freshbooks App') }
      response.should redirect_to integrations_applications_url
      flash = I18n.t('flash.application.update.success')
      request.flash[:notice] =~ /#{flash}/
      @account.reload
      @account.installed_applications.with_name('freshbooks').should_not be_nil
    end
  end

  def fb_app_configs_v1(title = 'Freshbooks App')
    {
      'title' => title,
      'api_url' => 'https://freshdesk4578.freshbooks.com/api/2.1/xml-in',
      'api_key' => 'dummytoken',
      'freshbooks_note' => 'Freshservice Ticket # {{ticket.id}}',
      'old_account' => true
    }
  end

  def fb_app_configs(title = 'Freshbooks App')
    {
      oauth_token: 'dummytoken',
      refresh_token: 'dummytoken',
      company_id: '4348631',
      token_renewal_date: '1602806034',
      freshbooks_note: ' Freshservice Ticket # {{ticket.id}}',
      title: title,
      account_id: '6OKplk',
      app_name: 'freshbooks'
    }
  end

  def redis_key(old_account = false)
    config_params = {
      app_name: 'freshbooks',
      oauth_token: 'dummytoken',
      refresh_token: 'dummytoken',
      company_id: '4348631',
      token_renewal_date: '1602806034',
      freshbooks_note: ' Freshservice Ticket # {{ticket.id}}'
    }
    config_params.merge!({ old_account: old_account }) if old_account
    key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, { account_id: @account.id, provider: 'freshbooks' })
    Redis::KeyValueStore.new(key_spec, config_params.to_json, { group: :integration })
  end
end
