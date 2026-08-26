# frozen_string_literal: true

require 'spec_helper'
require Rails.root.to_s.concat('/spec/api/controllers/channel/iam/shared_examples/required_features.rb')

RSpec.describe Channel::Iam::ApprovalsPlatformAuthenticator do

  describe '#required_features' do
    include_examples 'required_features', nil, []
  end

  describe '#build headers' do
    it 'generates jwt for requester' do
      requester = add_new_user(@account)
      requester.make_current
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      decoded_data = JWT.decode(token, APPROVALS_SERVICE_CONFIG[:api_token])[0]
      expect(decoded_data['type']).to be_eql('requester')
    end

    it 'generates jwt for agent' do
      agent = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] })
      agent.make_current
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      decoded_data = JWT.decode(token, APPROVALS_SERVICE_CONFIG[:api_token])[0]
      expect(decoded_data['type']).to be_eql('agent')
    end

    it 'generates jwt for system_user' do
      @account.all_users.find_by(user_role: User::USER_TYPE_CODE[:system_user]).make_current
      headers = described_class.new(nil).build_headers
      expect(headers).to have_key('authorization')
      token = headers['authorization'].split[1]
      decoded_data = JWT.decode(token, APPROVALS_SERVICE_CONFIG[:api_token])[0]
      expect(decoded_data['type']).to be_eql('system')
    end
  end
end
