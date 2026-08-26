# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AgentsController, type: :controller do
  setup :activate_authlogic

  before do
    @account.make_current
  end

  describe 'GET show authorization for agent profiles' do
    it 'denies access when logged in agent has only view_contacts privilege' do
      view_contacts_role = create_role(
        name: "view_contacts_only_#{SecureRandom.hex(4)}",
        privilege_list: %w[view_contacts]
      )

      agent1 = add_agent(@account, {
        email: "agent1_#{SecureRandom.hex(4)}@example.com",
        role: view_contacts_role.id,
        role_ids: [view_contacts_role.id]
      })
      agent2 = add_agent(@account, {
        email: "agent2_#{SecureRandom.hex(4)}@example.com"
      })

      log_in(agent1)
      get :show, params: { id: agent2.agent.id }

      expect(response).to redirect_to(support_login_path)
    end

    it 'allows access when logged in agent has view_agents privilege' do
      view_agents_role = create_role(
        name: "view_agents_#{SecureRandom.hex(4)}",
        privilege_list: %w[view_agents]
      )

      agent1 = add_agent(@account, {
        email: "agent1_with_view_agents_#{SecureRandom.hex(4)}@example.com",
        role: view_agents_role.id,
        role_ids: [view_agents_role.id]
      })
      agent2 = add_agent(@account, {
        email: "agent2_target_#{SecureRandom.hex(4)}@example.com"
      })

      log_in(agent1)
      get :show, params: { id: agent2.agent.id }

      expect(response).to be_successful
      expect(assigns(:agent).id).to eq(agent2.agent.id)
    end
  end
end
