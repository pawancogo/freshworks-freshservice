# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::UsersController do
  include UsersHelper
  include RolesHelper
  include GroupHelper
  setup :activate_authlogic

  describe '#index' do
    let(:new_group) { create_group(@account) }
    let(:new_role) { create_role({ name: Faker::Name.name, privilege_list: ['manage_ci', '0', 'view_ci'] }) }

    before do
      current_user = User.first.make_current
      log_in(current_user)
      add_test_agent(@account, { role: Role.find_by(name: 'Problem Manager').id })
      add_agent_to_group(@account, new_group, new_role)
    end

    def add_agent_to_group(account, group, role)
      add_agent(account, {
        name: Faker::Name.name,
        email: Faker::Internet.email,
        active: true,
        role: SpecConstants::DEFAULT_USER_ROLE,
        agent: 1,
        ticket_permission: 1,
        role_ids: [role.id],
        group_id: group.id
      })
    end

    context 'when agents is true' do
      it 'returns all agents with the expected attributes' do
        get :index, params: { agents: true }, format: :json
        response_body = JSON.parse(response.body)
        expect(response).to have_http_status(:ok)
        users = response_body['users']
        expect(users.count).to eq(@account.users.technicians.count)
        expect(users).to all(have_key('agent').and(have_key('email')).and(have_key('group_ids')).and(have_key('id')).and(have_key('name')))
      end
    end

    context 'when group_id is passed' do
      it 'returns agents belonging to the group_id' do
        get :index, params: { group_id: new_group.id }, format: :json
        response_body = JSON.parse(response.body)
        users = response_body['users']
        new_group_users_count = users.count { |user| user['group_ids'].include?(new_group.id) }
        expect(response).to have_http_status(:ok)
        expect(new_group_users_count).to eq(1)
      end
    end

    context 'when no params are passed' do
      it 'returns no users' do
        get :index, params: {}, format: :json
        response_body = JSON.parse(response.body)
        expect(response).to have_http_status(:ok)
        expect(response_body['users']).to be_empty
      end
    end
  end
end
