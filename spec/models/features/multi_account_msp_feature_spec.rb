# frozen_string_literal: true
require 'spec_helper'

RSpec.describe MultiAccountMspFeature do

  before(:each) do
    @account.features.multi_account_msp.destroy
    @account.clear_account_features_cache
    @account.reload
  end

  context '#create' do
    it 'should enable multi_account_msp feature for cloned account' do
      Account.current.features.multi_account_msp.destroy
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      @account.features.multi_account_msp.create
      @account.clear_account_features_cache
      expect(@account.features.reload.multi_account_msp.id).not_to be_nil
    end
  end
end
