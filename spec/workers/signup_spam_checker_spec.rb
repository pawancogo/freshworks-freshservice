# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SignupSpamChecker do
  setup :activate_authlogic
  context '#perform' do

    before_all do
      @account.make_current
    end

    it 'Should enqueue SignupSpamChecker job and should not delete the signup params key' do
      account_sign_up_params_key = Redis::RedisKeys.key(:account_sign_up_params, @account.id)
      BaseRedis::SpamWatcher.set_key_and_expiry(account_sign_up_params_key, { 'account_details' => { 'something' => 400, 'some_other_thing' => 'some value' } }.to_json, 259200) # 3 days
      Sidekiq::Worker.clear_all
      SignupSpamChecker.new.perform({})
      Sidekiq::Worker.clear_all
      expect(BaseRedis::SpamWatcher.get_key(account_sign_up_params_key)).not_to be_nil
    end
  end
end
