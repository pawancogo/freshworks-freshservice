# frozen_string_literal: true
require 'spec_helper'

describe CollaborationFeature do

  before do
    @account.features.collaboration.destroy
    @account.features.reload
  end

  it 'should not allow to create collaboration feature when deprecated_team_huddle? is true' do
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
    expect(@account.features.collaboration.create.errors.full_messages).to eq([I18n.t('collaboration.error.feature_not_supported')])
    @account.features.reload
    expect(@account.features.collaboration.create).not_to be_persisted
  end

  it 'should allow to create collaboration feature when deprecated_team_huddle? is false' do
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(false)
    @account.features.collaboration.create
    @account.features.reload
    expect(@account.features.collaboration).to be_persisted
  end

  context '#post_trigger_signup_callbacks' do
    before(:each) do
      @account.features.collaboration.create
      @account.clear_account_features_cache
      @account.reload

    end
    it 'should enqueue CollabPreEnableWorker' do
      expect_any_instance_of(CollaborationFeature).to receive(:enqueue_jobs)
      described_class.new.trigger_post_signup_callbacks
    end
  end
end
