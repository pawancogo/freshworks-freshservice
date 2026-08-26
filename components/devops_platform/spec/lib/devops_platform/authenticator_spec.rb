# frozen_string_literal: true

require 'spec_helper'
require Rails.root.to_s.concat('/spec/api/controllers/channel/iam/shared_examples/required_features.rb')

RSpec.describe DevopsPlatform::Authenticator do

  describe '#required_features' do
    include_examples 'required_features', nil, %i[devops_platform]
  end

  describe '#build headers' do
    before do
      # JWT generation does not need FreshID user create; skip to avoid flaky error_from_freshid
      # when $redis_others retains FRESHID_V2_MIGRATION from other specs in the suite.
      allow_any_instance_of(User).to receive(:freshid_v2_create_user?).and_return(false)
    end

    it 'generates jwt for user' do
      user = add_new_user(@account)
      user.make_current
      Timecop.freeze do
        headers = described_class.new(nil).build_headers
        private_key = OpenSSL::PKey::RSA.new(File.read('config/cert/iam-private.pem'))
        encoded_jwt = JWT.encode(payload, private_key, 'RS256', { kid: 'authz1' })
        expect(headers).to have_key('authorization')
        expect(headers['authorization'].split(' ').last).to eq(encoded_jwt)
      end
    end
  end

  private

  def payload
    {
      iss: 'fs-iam-service',
      iat: Time.now.to_i,
      exp: (Time.now.to_i + AuthHelper.token_expiry_time),
      user_id: current_user.id.to_s,
      product: 'freshservice',
      account_id: current_account.id.to_s,
      freshid_account_id: current_account.freshid_account_id.to_s,
      account_domain: current_account.full_domain,
      org_id: '',
      type: current_user.agent? ? 'agent' : 'requester',
      org_user_id: '',
      privileges: current_user.privilege?(:admin_tasks) && 1 || 0
    }
  end
end
