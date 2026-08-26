# frozen_string_literal: true

require 'spec_helper'

describe ServiceBot::SlackNotifyFreshreleaseWorker do

  before do
    new_installed_application = FactoryBot.build(:installed_application, application_id: Integrations::Application.find_by(name: 'freshrelease').id, account_id: @account.id, configs: {inputs: {'api_key': 'dummy', 'pivotal_update': '1', 'webhooks_applicationid': ['1106038'], domain: 'test.padayappa.in'}})
    allow_any_instance_of(Account).to receive(:installed_app_data).and_return(new_installed_application)
  end

  context 'when multi slack workspace is false' do
    it 'notify freshrelease when event is collab_app_installed' do
      allow_any_instance_of(IntegrationServices::Services::Freshrelease::SlackNotifier).to receive(:current_workspace).and_return(true)
      allow_any_instance_of(IntegrationServices::Services::Freshrelease::SlackNotifier).to receive(:channel_id).and_return('1234')
      response = double
      allow(response).to receive(:code).and_return(200)
      allow(response).to receive(:body).and_return({ freshrelease_account_domain: 'test.padayappa.in'}.to_json)
      allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
      Sidekiq::Testing.inline! do
        expect { ServiceBot::SlackNotifyFreshreleaseWorker.perform_async({ single_access_token: @agent.single_access_token, event: 'collab_app_installed' }) }.not_to raise_error
      end
    end

    it 'notify freshrelease when event is collab_app_uninstalled' do
      allow_any_instance_of(IntegrationServices::Services::Freshrelease::SlackNotifier).to receive(:current_workspace).and_return(false)
      response = double
      allow(response).to receive(:code).and_return(200)
      allow(response).to receive(:body).and_return({ freshrelease_account_domain: 'test.padayappa.in'}.to_json)
      allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
      Sidekiq::Testing.inline! do
        expect { ServiceBot::SlackNotifyFreshreleaseWorker.perform_async({ single_access_token: @agent.single_access_token, event: 'collab_app_uninstalled' }) }.not_to raise_error
      end
    end

    it 'does not notify freshrelease when event is collab_app_installed and installed app data is not service slack bot' do
      allow_any_instance_of(IntegrationServices::Services::Freshrelease::SlackNotifier).to receive(:current_workspace).and_return(false)
      Sidekiq::Testing.inline! do
        expect { ServiceBot::SlackNotifyFreshreleaseWorker.perform_async({ single_access_token: @agent.single_access_token, event: 'collab_app_installed' }) }.not_to raise_error
      end
    end
  end
end
