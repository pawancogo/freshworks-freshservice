# frozen_string_literal: true
require 'spec_helper'

describe IntegrationServices::Services::Freshrelease::SlackNotifier, type: :unit do
  include FreshreleaseConfig

  before do
    @app_id = Integrations::Application.find_by(name: 'freshrelease')
    stub_request(:get, 'https://gapi-staging.freshcloud.io/product/3/extensions/latest/service_bot_slack-freshservice.json').to_return(status: 200, body: '', headers: {})
    @new_installed_application = FactoryBot.build(:installed_application, application_id: @app_id.id, account_id: @account.id, configs: {inputs: {'api_key': 'dummytoken', 'pivotal_update': '1', 'webhooks_applicationid': ['1106038'], domain: 'test.padayappa.in'}})
    @new_installed_application.save(validate: false)
    # Mock app_updates to bypass marketplace API calls that are failing with 401
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:app_updates).and_return(true)
    bot_installed_application.save
  end

  after do
    @new_installed_application.destroy
    bot_installed_application.destroy
  end

  def bot_installed_application
    @_installed_application ||= begin
                                  return service_bot_installed if service_bot_installed
                                  @account.installed_applications.create(application: bot_application,
                                                                                 configs: {
                                                                                     'inputs' => { 'channel_id' => 1234},
                                                                                     'notifications' => { 'ticket_status_change' => true, 'ticket_reply' => true,
                                                                                                          'sr_approval' => true, 'change_approval' => true },
                                                                                     'virtual_agent' => true
                                                                                 })
                                end
  end

  def service_bot_installed
    Integrations::InstalledApplication.find_by(application_id: bot_application.id)
  end

  def slack_application
    Integrations::Application.find_by(name: 'service_bot_slack')
  end

  def bot_application
    @_application ||= begin
                        return slack_application if slack_application
                        Integrations::Application.create(
                            name: 'service_bot_slack',
                            display_name: 'integrations.servicebot.slack.label',
                            description: 'integrations.servicebot.slack.description',
                            listing_order: 53,
                            options: { direct_install: true,
                                       auth_url: '/integrations/service_bot/slack/oauth',
                                       edit_url: '/integrations/service_bot/slack/edit' },
                            application_type: 'slack'
                        )
                      end
  end

  it 'should send channel_id along with params to fr' do
    # Mock WorkspaceResource.all to return workspace with channel_id
    workspace = double('WorkspaceResource',
      configs: { 'inputs' => { 'channel_id' => 1234 } }
    )
    allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([workspace])

    uri = "https://#{Account.current.fr_app.configs[:inputs][:domain]}/fw_api/accounts/event_callback"
    stub_request(:post, uri).to_return({status: 200, headers: {}, body: 'text'})
    params = IntegrationServices::Services::Freshrelease::SlackNotifier.new({ single_access_token: @agent.single_access_token, event: 'collab_app_installed' }).send(:prepare_params)
    expected = {
            event: 'collab_app_installed',
            details: {
                type: 'slack',
                channel_id: 1234
            }
        }
    params[:setting].should eql expected
  end

  it 'should not send channel_id in params to fr for uninstall event' do

    uri = "https://#{Account.current.fr_app.configs[:inputs][:domain]}/fw_api/accounts/event_callback"
    stub_request(:post, uri).to_return({status: 200, headers: {}, body: 'text'})
    params = IntegrationServices::Services::Freshrelease::SlackNotifier.new({ single_access_token: @agent.single_access_token, event: 'collab_app_uninstalled' }).send(:prepare_params)
    expected = {
        event: 'collab_app_uninstalled',
        details: {
            type: 'slack'
        }
    }
    params[:setting].should eql expected
  end

  it 'should use ServiceBot::Slack::WorkspaceResource with multi slack workspace' do
    workspace_double = double('WorkspaceResource')
    allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([workspace_double])

    notifier = IntegrationServices::Services::Freshrelease::SlackNotifier.new({ single_access_token: @agent.single_access_token, event: 'collab_app_installed' })
    expect(notifier.send(:current_workspace)).to eq(workspace_double)
  end

  it 'should handle case when installed_app_data returns nil' do
    allow(Account.current).to receive(:installed_app_data).with(:service_bot_slack).and_return(nil)

    notifier = IntegrationServices::Services::Freshrelease::SlackNotifier.new({ single_access_token: @agent.single_access_token, event: 'collab_app_installed' })
    expect(notifier.send(:current_workspace)).to be_nil
    expect(notifier.send(:channel_id)).to be_nil
  end

end
