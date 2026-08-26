# frozen_string_literal: true
require 'spec_helper'

describe ServiceBot::Msteams::NotifyUpgradeToAdmins do
  context 'When account users on v1' do
    it 'should push authorize template' do
      expect_any_instance_of(ServiceBot::Msteams::NotifyUpgradeToAdmins).to receive(:post_notification_to_msteams).at_least(:once)
      @agent.make_current
      @account.make_current
      # Mock app_updates to bypass marketplace API calls
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:app_updates).and_return(true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:generate_jwt_token).and_return('1034')
      stub_request(:post, 'http://54d77271.ngrok.io/fs/install').
        with(
          body: "{\"user_id\":#{User.current.id},\"auth_key\":\"1034\",\"tenant_id\":\"99234c5f-5b36-462f-b7cd-9d220b5cbf91\",\"domain\":\"localhost.freshgenie.com\",\"portal_url\":\"localhost.freshgenie.com\"}",
          headers: {
            'Accept' => 'application/json',
            'Content-Type' => 'application/json'
          }).
        to_return(status: 200, body: '', headers: {})
      installed_application
      allow_any_instance_of(ServiceBot::Message::PayloadFactory).to receive(:channel_id).and_return(1034)
      allow_any_instance_of(Account).to receive(:ms_teams_v2?).and_return(true)
      ServiceBot::Msteams::NotifyUpgradeToAdmins.new.call
    end
  end

  context 'When account users on v2' do
    it 'should not push authorize template' do
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).never
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:generate_jwt_token).and_return('1034')
      allow_any_instance_of(ServiceBot::Msteams::NotifyUpgradeToAdmins).to receive(:v1_account?).and_return(false)
      @agent.make_current
      @account.make_current
      stub_request(:post, 'http://54d77271.ngrok.io/fs/install').
        with(
          body: "{\"user_id\":#{User.current.id},\"auth_key\":\"1034\",\"tenant_id\":\"99234c5f-5b36-462f-b7cd-9d220b5cbf91\",\"domain\":\"localhost.freshgenie.com\",\"portal_url\":\"localhost.freshgenie.com\"}",
          headers: {
            'Accept' => 'application/json',
            'Content-Type' => 'application/json'
          }).
        to_return(status: 200, body: '', headers: {})
      installed_application
      ServiceBot::Msteams::NotifyUpgradeToAdmins.new.call
    end
  end

  def msteams_installed_app
    application_id = 35
    @ms_config = {inputs: {app_name: 'msteams', 'tenant_id': '6cdfee3a-1922-41c3-8e74-f4ae694fae8a', channel_id: 1094}}
    installed_application = FactoryBot.build(:installed_application, application_id: application_id, account_id: @account.id, configs: @ms_config)
    installed_application.save
  end

  def installed_application
    @_installed_application ||= begin
                                  return service_bot_installed if service_bot_installed
                                  @account.installed_applications.create(application: application,
                                                                                 configs: {
                                                                                   inputs: {'agent_updated' => true, 'reply_added' => true, 'note_added' => true, 'status_or_priority_changed' => true, 'group_updated' => true, 'service_request' => true, 'agent_change_approval' => true, 'requester_ticket_reply_added' => true, 'requester_ticket_resolved' => true, 'requester_service_request_approval' => true, 'requester_change_approval' => true, 'ml_suggestions' => true, 'app_name' => 'msteams', 'tenant_id' => '99234c5f-5b36-462f-b7cd-9d220b5cbf91', :channel_id => 7839231326598228, 'msteams_setup_completed' => true}

                                                                                 })
                                end
  end

  def application
    @_application ||= begin
                        return ms_application if ms_application
                        Integrations::Application.create(
                          name: 'msteams',
                          display_name: 'integrations.servicebot.slack.label',
                          description: 'integrations.servicebot.slack.description',
                          listing_order: 53,
                          options: { direct_install: true,
                                     auth_url: '/integrations/service_bot/msteams/oauth',
                                     edit_url: '/integrations/service_bot/msteams/edit' },
                          application_type: 'msteams'
                        )
                      end
  end

  def service_bot_installed
    Integrations::InstalledApplication.find_by(application_id: application.id)
  end

  def ms_application
    Integrations::Application.find_by(name: 'msteams')
  end
end
