# frozen_string_literal: true
require 'spec_helper'

describe Integrations::GoogleCalendarController do
  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
    @portal = @account.main_portal
  end

  describe 'google_calendar integration actions (update, edit)' do
    before(:each) do
     allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
     allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
     allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
   end
    before_all do
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
        @google_app = FactoryBot.build(
          :installed_application,
          application_id: Integrations::Application.find_by(name: 'google_calendar').id,
          account_id: @account.id,
          configs: { inputs: google_config_params }
        )
        @google_app.save
      end
    end

    it 'renders edit google_calendar configuration page' do
      get :edit
      response.should render_template 'integrations/google_calendar/google_calendar_settings'
      response.body.should =~ /update/
    end

    it '#PUT update google_calendar' do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
      put :update, params: { 'configs' => google_config_params }
      response.should redirect_to integrations_applications_url
      msg = I18n.t('flash.application.update.success')
      flash[:notice] =~ /#{msg}/
      @google_app.reload
    end

    it '#PUT update google_calendar fails to update' do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:save!).and_raise('Exception')
      put :update, params: { 'configs' => google_config_params }
      response.should redirect_to integrations_applications_url
      flash[:error].should eql I18n.t('flash.application.update.error')
    end
  end

  def google_config_params
    params = {
       'allow_task' => '1',
       'allow_changes' => '1',
       'allow_project_task' => '1',
       'cab_meetings' => '1',
       'allow_problems' => '1',
       'allow_releases' => '1',
       'allow_tickets' => '1',
       'use_wlm_dates' => '0'
     }
    params
  end

end
