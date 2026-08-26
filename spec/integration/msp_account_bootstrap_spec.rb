# frozen_string_literal: true

RSpec.describe 'MSP Account bootstrap', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper

  describe 'agent group creation on an MSP account' do
    before do
      Account.reset_current_account
      User.reset_current
      allow_any_instance_of(Account).to receive(:agent_password_policy_from_cache).and_return(nil)
      allow_any_instance_of(Users::Helper).to receive(:find_client_based_on_email_domain).and_return(true)

      domain = "msptest-#{SecureRandom.hex(4)}"
      signup = Signup.new(
        account_name: 'MSP Test Account',
        account_domain: domain,
        locale: I18n.default_locale,
        user_name: 'MSP Admin',
        user_password: 'test1234',
        user_password_confirmation: 'test1234',
        user_email: "mspadmin_#{SecureRandom.hex(4)}@example.com",
        user_helpdesk_agent: true,
        user_api_key_enabled: true,
        ws_signup_params: {}
      )
      raise "Signup failed: #{signup.errors.full_messages.join(', ')}" unless signup.save

      @account = signup.account
      @account.update_column(:mode, AccountConstants::ACCOUNT_MODES[:msp])
      @account.make_current

      enable_feature(:msp_plugin)
      @account.reset_feature_from_cache_variable

      @admin = signup.user
      host! @account.full_domain
    end

    let(:headers) { {} }
    let(:auth_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(@admin)) }

    it 'creates an agent group with a member on the MSP account', testID: '-' do
      agent_email = "mspagent_#{SecureRandom.hex(4)}@example.com"
      create_agent(
        email: agent_email,
        first_name: 'MSP Agent',
        roles: nil,
        headers: auth_headers
      )

      expect(response).to have_http_status(:created)
      agent = JSON.parse(response.body)['agent']

      group_name = "MSP Group #{SecureRandom.hex(4)}"
      create_agent_group(
        name: group_name,
        description: 'Created on MSP account',
        members: [agent['id']],
        headers: auth_headers
      )

      expect(response).to have_http_status(:created)
      group = JSON.parse(response.body)['group']
      expect(group['id']).to be_present
      expect(group['name']).to eq(group_name)
      expect(group['description']).to eq('Created on MSP account')
      expect(group['members']).to include(agent['id'])

      get_agent_group(id: group['id'], headers: auth_headers)
      expect(response).to have_http_status(:ok)
      fetched = JSON.parse(response.body)['group']
      expect(fetched['id']).to eq(group['id'])
      expect(fetched['members']).to include(agent['id'])
    end
  end
end
