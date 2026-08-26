# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ServiceBot::Slack::Workspace::Add do

  let(:params) do
    {
      name: 'test-workspace',
      channel_id: 12345,
      channel_unique_id: 'ABCD1234'
    }
  end
  let(:config_data) do
    {
       workspace_name: 'test-workspace',
       channel_id: 12345,
       version: '3',
       notifications: {
         ticket_status_change: true,
         ticket_reply: true,
         sr_approval: true,
         change_approval: true
       },
       virtual_agent: true
    }
  end
  let(:integrated_resource) do
    instance_double(
      Integrations::IntegratedResource,
      remote_integratable_id: 'ABCD1234',
      local_integratable_id: 1,
      local_integratable_type: 'SLACK',
      config_data: config_data
    )
  end
  let(:application) do
    Integrations::Application.find_by(name: 'service_bot_slack')
  end

  describe '#call' do
    context 'when slack_app is present' do
      it 'creates a workspace and save slack_app' do
        build_params = {
         remote_integratable_id: 'ABCD1234',
         local_integratable_id: 1,
         local_integratable_type: 'SLACK',
         config_data: config_data
        }
        slack_app = instance_double(Integrations::InstalledApplication)
        allow(Account).to receive(:current).and_return(instance_double(Account, slack_app: slack_app, mee_slack_reactions_write?: false, mee_multi_modal_support?: false))
        allow(slack_app).to receive(:integrated_resources).and_return(double(:integrated_resources))
        allow(Integrations::Application).to receive(:find_by).with(name: 'service_bot_slack').and_return(application)
        allow(slack_app.integrated_resources).to receive(:build).with(build_params).and_return(integrated_resource)
        allow(slack_app).to receive(:save).and_return(true)
        expect(slack_app).to receive(:save)
        ServiceBot::Slack::Workspace::Add.new(params: params).call
      end
    end
    context 'when slack_app is not present' do
      it 'creates workspace and new_slack_app' do
        build_params = {
         application: application,
         configs: {}
       }
        workspace_build_params = {
         remote_integratable_id: 'ABCD1234',
         local_integratable_id: 1,
         local_integratable_type: 'SLACK',
         config_data: config_data
        }
        allow(Account).to receive(:current).and_return(instance_double(Account, slack_app: nil, installed_applications: double(:installed_applications), mee_slack_reactions_write?: false, mee_multi_modal_support?: false))
        new_slack_app = instance_double(Integrations::InstalledApplication, save: true)
        allow(new_slack_app).to receive(:integrated_resources).and_return(double(:integrated_resources))
        allow(Account.current.installed_applications).to receive(:build).with(build_params).and_return(new_slack_app)
        allow(new_slack_app.integrated_resources).to receive(:build).with(workspace_build_params).and_return(integrated_resource)
        expect(new_slack_app).to receive(:save)
        ServiceBot::Slack::Workspace::Add.new(params: params).call
      end
    end
  end

  describe '#errors' do
    it 'delegates errors to installed_app' do
      slack_app = instance_double(Integrations::InstalledApplication, save: false, errors: ['Error message'])
      allow(Account).to receive(:current).and_return(instance_double(Account, slack_app: slack_app, mee_slack_reactions_write?: false))
      expect(ServiceBot::Slack::Workspace::Add.new(params: nil).errors).to eq(['Error message'])
    end
  end
end
