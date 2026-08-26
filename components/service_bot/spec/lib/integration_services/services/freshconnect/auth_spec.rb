# frozen_string_literal: true

require 'spec_helper'

RSpec.describe IntegrationServices::Services::Freshconnect::Auth do

  class AuthTest
    include IntegrationServices::Services::Freshconnect::Auth
    def initialize(account)
      @account = account
    end
  end

  it 'provides the jwt_token' do
    expect(AuthTest.new(@account).send(:headers)).to be_truthy
  end
end
