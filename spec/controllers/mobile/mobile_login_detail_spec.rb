# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Mobile::Controllers::MobileLoginDetail do
  include Mobile::Controllers::MobileLoginDetail
  include MobileHelper

  before(:each) do
    @account.make_current
    api_login
  end

  it 'should return false' do
    begin
      user = ''
      result = store_details_for_app_user(user)
      expect(result).to be false
    rescue
      expect(result).to be nil
    end
  end

  it 'should return true' do
    Sidekiq::Testing.inline! do
      user = add_test_agent(@account)
      result = store_details_for_app_user(user)
      expect(result).to be true
      expect(user.reload.last_app_login_time).to_not be_nil
    end
  end
end
