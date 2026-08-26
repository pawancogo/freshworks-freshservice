# frozen_string_literal: true

require 'spec_helper'

describe FreshreleaseWorker do
  include IntegrationsHelper

  describe 'notification polling' do
    it 'should poll freshrelease notification message' do
      begin
        notification = {'account_full_domain' => Account.current.full_domain, 'event_type' => 'daily_overview', 'payload_s3_path' => 'fr/s3/path', 'message_id' => 'id1'}
        allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
        allow($freshrelease_notification_sqs).to receive(:bulk_poll).and_yield(notification)
        expect_any_instance_of(FreshreleaseWorker).to receive(:process_freshrelease_email_notifications).with(notification).and_call_original
        Sidekiq::Testing.inline! do
          FreshreleaseWorker.perform_async({ action: 'poll_freshrelease_sqs' })
        end
      ensure
        Account.reset_current
      end
    end

    it 'should poll freshrelease notification message and not send email when its deleted sandbox account' do
      begin
        notification = {'account_full_domain' => Account.current.full_domain, 'event_type' => 'daily_overview', 'payload_s3_path' => 'fr/s3/path', 'message_id' => 'id1'}
        allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
        FactoryBot.create(:cloned_instance, cloned_account_id: Account.current.id, status: InstanceManagement::ClonedInstance.deleted_statuses.first)
        allow($freshrelease_notification_sqs).to receive(:bulk_poll).and_yield(notification)
        expect_any_instance_of(FreshreleaseWorker).to_not receive(:process_freshrelease_email_notifications).with(notification)
        Sidekiq::Testing.inline! do
          FreshreleaseWorker.perform_async({ action: 'poll_freshrelease_sqs' })
        end
      ensure
        InstanceManagement::ClonedInstance.where(cloned_account_id: Account.current.id).destroy_all
        Account.reset_current
      end
    end

    it 'should poll freshrelease notification message when sandbox account is not deleted' do
      begin
        notification = {'account_full_domain' => Account.current.full_domain, 'event_type' => 'daily_overview', 'payload_s3_path' => 'fr/s3/path', 'message_id' => 'id1'}
        allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
        FactoryBot.create(:cloned_instance, cloned_account_id: Account.current.id)
        allow($freshrelease_notification_sqs).to receive(:bulk_poll).and_yield(notification)
        expect_any_instance_of(FreshreleaseWorker).to receive(:process_freshrelease_email_notifications).with(notification).and_call_original
        Sidekiq::Testing.inline! do
          FreshreleaseWorker.perform_async({ action: 'poll_freshrelease_sqs' })
        end
      ensure
        InstanceManagement::ClonedInstance.where(cloned_account_id: Account.current.id).destroy_all
        Account.reset_current
      end
    end
  end

  it 'should call freshrelease api with 200 response' do
    begin
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'freshrelease'})
      response = double
      allow(response).to receive(:code).and_return(200)
      allow(response).to receive(:body).and_return({ freshrelease_account_domain: 'test.padayappa.in' }.to_json)
      allow_any_instance_of(ServiceHelpers::FreshreleaseServiceClient).to receive(:make_request).and_return(response)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:configs).and_return({ inputs: { domain: 'test.padayappa.in' } })
      @account.make_current
      @agent.make_current
      Sidekiq::Testing.inline! do
        FreshreleaseWorker.perform_async({ action: 'api_call', api: 'signup_account', params: { placeholder: nil, query_params: nil } })
      end
      expect(@account.fr_app.present?).to eq(true)
    ensure
      Account.reset_current
      User.reset_current
    end
  end
end
