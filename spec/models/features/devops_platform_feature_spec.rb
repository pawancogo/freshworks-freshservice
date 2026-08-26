# frozen_string_literal: true
require 'spec_helper'

RSpec.describe DevopsPlatformFeature do

  before(:each) do
    @account.features.devops_platform.destroy
    @account.clear_account_features_cache
    @account.reload
  end

  it 'should call register_devops_service in trigger_post_signup_callbacks' do
    feature = DevopsPlatformFeature.new
    expect(feature).to receive(:register_devops_service)
    feature.trigger_post_signup_callbacks
  end

  it 'should call register_devops_service in after_commit on create' do
    @account.features.devops_platform.destroy
    expect(DevopsPlatform::Public::AccountService).to receive(:create).with(no_args)
    @account.features.devops_platform.create
  end

  it 'should call update_devops_account in after_commit on destroy' do
    @account.features.devops_platform.create
    expect(DevopsPlatform::Public::AccountService).to receive(:update).with({ 'status': DevopsPlatform::Public::Constants::ACCOUNT_STATUS[:inactive] })
    @account.features.devops_platform.destroy
  end

  it 'should add error if account does not have itil_modules feature' do
    @account.features.itil_modules.destroy
    @account.features.reload
    feature = @account.features.devops_platform.create
    expect(feature.errors[:base]).to include('Devops Management can be added only for ITIL modules supported accounts')
  end

  context '#post_trigger_signup_callbacks' do
    it 'should push data to service' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        expect_any_instance_of(DevopsPlatformFeature).to receive(:register_devops_service).and_call_original
        described_class.new.trigger_post_signup_callbacks
        job = DevopsPlatform::ManageAccount.jobs.first
        expect(job['class']).to eq('DevopsPlatform::ManageAccount')
      end
    end
  end
end
