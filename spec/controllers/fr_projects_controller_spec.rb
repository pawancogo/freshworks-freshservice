require 'spec_helper'

RSpec.describe FrProjectsController do
  include RolesHelper
  include IntegrationsHelper

  describe 'project analytics cases' do
    setup :activate_authlogic

    before(:each) do
      now = (Time.now.to_f * 1000).to_i
      role = create_role({ name: "Sample Admin Role -  #{now}",
                           privilege_list: %w[manage_tickets manage_agents manage_change_templates view_admin view_manage_project_task_reports] })
      agent = add_test_agent(@account, { role: role.id })
      log_in(agent)
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'freshrelease'})
    end

    it 'should set fr projects analytics for selected tab' do
      begin
        response = double
        allow(response).to receive(:code).and_return(200)
        allow(response).to receive(:body).and_return({ url: 'test.padayappa.in' }.to_json)
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:configs).and_return({ inputs: { domain: 'test.padayappa.in' } })
        get :index
        expect(@controller.instance_variable_get(:@projects_reports_url)).to eq('test.padayappa.in&mode=classic&theme=light')
      end
    end

    it 'should set fr projects analytics for selected tab with additional path' do
      begin
        response = double
        allow(response).to receive(:code).and_return(200)
        allow(response).to receive(:body).and_return({ url: 'test.padayappa.in' }.to_json)
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:configs).and_return({ inputs: { domain: 'test.padayappa.in' } })
        get :index, params: { path: 'reports/1' }
        expect(@controller.instance_variable_get(:@projects_reports_url)).to eq('test.padayappa.in&mode=classic&theme=light&route=reports%2F1')
      end
    end

    it 'should not set fr projects report url for selected tab', focus: true do
      begin
        response = double
        allow(response).to receive(:code).and_return(400)
        allow(response).to receive(:body).and_return({ error: true }.to_json)
        allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:configs).and_return({ inputs: { domain: 'test.padayappa.in' } })
        get :index
        expect(@controller.instance_variable_get(:@projects_reports_url)).to eq(nil)
      end
    end

    it 'should append theme parameters to projects reports URL' do
      allow_any_instance_of(described_class).to receive(:classic_ui_enabled?).and_return(false)
      response = double
      allow(response).to receive(:code).and_return(200)
      allow(response).to receive(:body).and_return({ url: 'test.padayappa.in' }.to_json)
      allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:configs).and_return({ inputs: { domain: 'test.padayappa.in' } })
      get :index
      expected_url = 'test.padayappa.in&mode=dew&theme=light'
      expect(@controller.instance_variable_get(:@projects_reports_url)).to eq(expected_url)
    end

    it 'should redirect to subscriptions page on account suspension' do
      @account.subscription.state = 'suspended'
      @account.subscription.sneaky_save_and_clear_cache
      get :index
      response.should be_redirect
      response.body =~ %r{#{@account.full_domain}\/subscription}
      @account.subscription.state = 'trial'
      @account.subscription.sneaky_save_and_clear_cache
    end
  end
end
