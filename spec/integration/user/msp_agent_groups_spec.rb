# frozen_string_literal: true

RSpec.describe 'MSP Account bootstrap', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper

  describe 'agent group creation on an MSP account' do
    let(:headers) { {} }
    let(:auth_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(@admin)) }

    before do
      @admin = @account.account_managers.first
    end

    it 'creates an agent group with a member on the MSP account', testID: '-', msp: true do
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
