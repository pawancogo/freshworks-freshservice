# frozen_string_literal: true

RSpec.describe 'Account bootstrap', type: :request do
  include Integration::UserManagement::AgentApiHelper

  describe 'agent creation on a new account' do
    before do
      Account.reset_current_account
      User.reset_current
      allow_any_instance_of(Account).to receive(:agent_password_policy_from_cache).and_return(nil)

      domain = "inttest-#{SecureRandom.hex(4)}"
      signup = Signup.new(
        account_name: 'Bootstrap Test Account',
        account_domain: domain,
        locale: I18n.default_locale,
        user_name: 'Admin',
        user_password: 'test1234',
        user_password_confirmation: 'test1234',
        user_email: "admin_#{SecureRandom.hex(4)}@example.com",
        user_helpdesk_agent: true,
        user_api_key_enabled: true,
        account_mode: AccountConstants::ACCOUNT_MODES[AccountConstants::ITSM_ACCOUNT_MODE],
        cloud_type_params: { name: 'ITSM', template_type: 'it', template_type_id: 1 },
        ws_signup_params: { template_type: 'it', msp: false }
      )
      raise "Signup failed: #{signup.errors.full_messages.join(', ')}" unless signup.save

      @account = signup.account
      @admin = signup.user
      host! @account.full_domain
    end

    let(:headers) { {} }
    let(:auth_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(@admin)) }

    it 'creates an agent on a freshly provisioned account', testID: '-' do
      email = "newagent_#{SecureRandom.hex(4)}@example.com"

      create_agent(
        email: email,
        first_name: 'Bootstrap Agent',
        roles: nil,
        headers: auth_headers
      )

      expect(response).to have_http_status(:created)
      agent = JSON.parse(response.body)['agent']
      expect(agent['id']).to be_present
      expect(agent['email']).to eq(email)
      expect(agent['first_name']).to eq('Bootstrap Agent')

      get_agent(user_id: agent['id'], headers: auth_headers)
      expect(response).to have_http_status(:ok)
      fetched = JSON.parse(response.body)['agent']
      expect(fetched['id']).to eq(agent['id'])
      expect(fetched['email']).to eq(email)

      list_agents(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      agents = JSON.parse(response.body)['agents']
      agent_emails = agents.map { |a| a['email'] }
      expect(agent_emails).to include(email)
      expect(agent_emails).not_to include('sample@freshservice.com')
    end
  end
end
