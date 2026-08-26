# frozen_string_literal: false

require 'spec_helper'

describe Billing::Features::RemoveFeaturesWorker do

  setup :activate_authlogic

  before_all do
    ActsAsTenant.current_tenant = @account
    @account.make_current
  end

  before(:each) do
    @account.reload
    log_in(@agent)
  end

  it { is_expected.to be_retryable 0 }

  it { is_expected.to be_processed_in :remove_features }

  describe 'RemoveFeaturesWorker failure cases' do
    before_all do
      @account.make_current
      @primary_ws = Workspace.find_by(primary: true).make_current
    end

    after(:all) do
      @account.make_current
    end

    it 'nil args' do
      expect(described_class.new.perform(nil)).to be_eql(false)
      expect(Thread.current["remove_features_#{Account.current.id}"]).to be_nil
    end

    it 'features_list args nil' do
      expect(described_class.new.perform({account_id: @account.id})).to be_eql(false)
      expect(Thread.current["remove_features_#{Account.current.id}"]).to be_nil
    end

    it 'raise exception' do
      allow_any_instance_of(Account).to receive(:features_included?).and_raise('Exception')
      expect(Rails.logger).to receive(:error).with("Error with Account id: #{@account.id}, features_list: [\"secret_groups\"], error: Exception").once
      expect(NewRelic::Agent).to receive(:notice_error).with(Exception, {description: "Error with Account id: #{@account.id}, features_list: [\"secret_groups\"]"}).once
      described_class.new.perform({account_id: @account.id, features_list: ['secret_groups']})
      expect(Thread.current["remove_features_#{Account.current.id}"]).to be_nil
    end

  end
end
