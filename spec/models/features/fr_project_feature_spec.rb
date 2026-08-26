# frozen_string_literal: true
require 'spec_helper'

describe FrProjectFeature do

  before(:each) do
    @account.features.fr_project.create
    @account.clear_account_features_cache
    @account.reload
  end

  let(:access_token) { 'test_token' }
  let(:organisation_domain) { Faker::Name.name }

  context '#post_trigger_signup_callbacks' do
    it 'Should notify freshrelease status to slack' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(FrProjectFeature).to receive(:new_gen_pm_data_exists?).and_return(true)
        allow_any_instance_of(FrProjectFeature).to receive(:single_access_token).and_return(access_token)
        expect_any_instance_of(FrProjectFeature).to receive(:notify_slack_status_to_freshrelease).and_call_original
        described_class.new.trigger_post_signup_callbacks
        job = ServiceBot::SlackNotifyFreshreleaseWorker.jobs[0]
        job['args'][0]&.delete('current_user_id')
        expect(job['args'][0]).to eq({ single_access_token: access_token, event: 'collab_app_uninstalled' }.deep_stringify_keys)
        expect(job['class']).to eq('ServiceBot::SlackNotifyFreshreleaseWorker')
      end
    end

    it 'Should create fr account' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        allow_any_instance_of(FrProjectFeature).to receive(:new_gen_pm_data_exists?).and_return(false)
        allow_any_instance_of(Account).to receive(:organisation).and_return(Organisation.new(org_uid: '1234'))
        allow_any_instance_of(Account).to receive(:organisation_domain).and_return(organisation_domain)
        expect_any_instance_of(FrProjectFeature).to receive(:create_fr_account).and_call_original
        described_class.new.trigger_post_signup_callbacks
        job = Freshid::V2::FrAccountCreateByBundle.jobs[0]
        job['args'][0]&.delete('current_user_id')
        expect(job['args'][0]).to eq({ organisation_id: '1234', org_domain: organisation_domain, account_domain: account.full_domain, pod_region: PodConfig['CURRENT_REGION'], user_id: account.agents.first.user.id, is_upgrade: false }.deep_stringify_keys)
        expect(job['class']).to eq('Freshid::V2::FrAccountCreateByBundle')
      end
    end
  end
end
