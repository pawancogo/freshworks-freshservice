# frozen_string_literal: true
require 'spec_helper'
describe Integrations::WorkflowMaxController do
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
      @account.installed_app_data(:workflow_max).destroy unless @account.installed_app_data(:workflow_max).nil?
      @installed_app = {}
      get :edit
      expect(response).to redirect_to '/integrations/applications'
      request.flash[:error].should eql I18n.t(:'integrations.workflow_max.message.no_app_found')
    end
  end

  describe 'Workflow_max actions (update, edit)' do
    before do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
      @account.installed_app_data(:workflow_max).destroy unless @account.installed_app_data(:workflow_max).blank?
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @wfm_app = FactoryBot.build(:installed_application, 'application_id' => Integrations::Application.find_by(name: 'workflow_max').id, 'account_id' => @account.id, 'configs' => { inputs: wfm_app_configs })
      @wfm_app.save
    end
    it '# PUT update workflow_max app' do
      put :update, params: { 'configs' => wfm_app_configs('Latest Workflow_max App') }
      response.should redirect_to integrations_applications_url
      flash = I18n.t('flash.application.update.success')
      request.flash[:notice] =~ /#{flash}/
      @wfm_app.reload
    end
  end

  describe '# POST install' do
    it 'should install Workflow_max' do
      stub_request(:get, 'https://api.xero.com/connections/me/').with(
        headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummytoken',
          'Content-Type' => 'application/xml',
          'User-Agent' => 'Freshdesk'
        }).to_return(status: 200, headers: {})
      redis_key.set_key
      post :install, params: { 'configs' => wfm_app_configs }
      response.should redirect_to integrations_applications_url
      flash = I18n.t(:'flash.application.install.success')
      request.flash[:notice].should eql "#{flash}"
      @account.reload
      @account.installed_applications.with_name('workflow_max').should_not be_nil
    end
  end

  describe 'Workflowmax migrate from v1 to v3' do
    before do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
      @account.installed_app_data(:workflow_max).destroy unless @account.installed_app_data(:workflow_max).blank?
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      @wfm_app = FactoryBot.build(:installed_application, 'application_id' => Integrations::Application.find_by(name: 'workflow_max').id, 'account_id' => @account.id, 'configs' => { inputs: wfm_app_configs_v1 })
      @wfm_app.save
      redis_key(true).set_key
    end

    it '# PUT update - workflow_max configuration page' do
      stub_request(:get, 'https://api.xero.com/connections/me/').with(
        headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer eyJhbGciOiJSUzI1NiIs',
          'Content-Type' => 'application/xml',
          'User-Agent' => 'Freshdesk'
        }).to_return(status: 200, headers: {})
      put :update, params: { 'configs' => wfm_app_configs_v1('Latest Workflowmax App') }
      @wfm_app = FactoryBot.build(:installed_application, 'application_id' => Integrations::Application.find_by(name: 'workflow_max').id, 'account_id' => @account.id, 'configs' => { inputs: wfm_app_configs_v1 })
      @wfm_app.save
      response.should redirect_to integrations_applications_url
      flash = I18n.t('flash.application.update.success')
      request.flash[:notice] =~ /#{flash}/
    end

    it '# PUT error while update workflow_max app' do
      allow(controller).to receive(:sanitize_params).and_raise('Exception')
      put :update, params: { 'configs' => wfm_app_configs('Latest Workflowmax App') }
      response.should redirect_to integrations_applications_url
      flash = I18n.t('flash.application.update.success')
      request.flash[:notice] =~ /#{flash}/
      @account.reload
      @account.installed_applications.with_name('Latest Workflowmax App').should_not be_nil
    end
  end

  def wfm_app_configs_v1(title = 'Workflowmax App')
    {
      title: 'title',
      api_url: 'https://api.workflowmax.com/',
      api_key: 'dummytoken',
      workflow_max_note: 'Freshservice Ticket # {{ticket.id}}',
      old_account: true
    }
  end

  def wfm_app_configs(title = 'Workflowmax App')
    {
      oauth_token: 'dummytoken',
      refresh_token: 'dummytoken',
      company_id: '4348631',
      token_renewal_date: '1602806034',
      workflow_max_note: ' Freshservice Ticket # {{ticket.id}}',
      title: 'workflow_max',
      account_id: '6OKplk',
      app_name: 'workflow_max'
    }
  end

  def redis_key(old_account = false)
    config_params = {
      app_name: 'workflow_max',
      oauth_token: 'dummytoken',
      refresh_token: 'dummytoken',
      token_renewal_date: '1602806034',
      workflow_max_note: ' Freshservice Ticket # {{ticket.id}}'
    }
    config_params.merge!({ old_account: old_account }) if old_account
    key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, { account_id: @account.id, provider: 'workflow_max' })
    Redis::KeyValueStore.new(key_spec, config_params.to_json, { group: :integration })
  end
end
