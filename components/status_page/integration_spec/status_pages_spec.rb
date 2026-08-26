# frozen_string_literal: true

require 'integration_spec_helper'

::RSpec.describe 'API Status Pages', type: :request do
  include UsersHelper
  include RolesHelper

  # Setup account context before any let statements
  before_all do
    @account = make_account_current
  end

  # Agent with manage_status_page_configs for success-path requests
  let(:status_page_config_role) { create_role(privilege_list: %w[manage_status_page_configs]) }
  let(:agent) { add_test_agent(@account, role: status_page_config_role.id) }
  let(:agent_without_access) { create(:user_agent) }
  let(:workspace) { Workspace.primary_workspace }
  let(:headers) { {} }

  let(:valid_payload) do
    {
      status_page: {
        name: 'Test Status Page',
        domain: "teststatuspage.status.#{AppConfig['base_domain'][Rails.env]}",
        private: false
      }
    }
  end

  before do
    make_account_current do |_account|
      enable_feature(:status_page)
    end
    Workspace.primary_workspace&.make_current

    allow_any_instance_of(Account).to receive(:organisation_from_cache)
                                    .and_return(Organisation.new(domain: Faker::Internet.domain_name, org_uid: Faker::Number.number(digits: 6)))

  end

  after do
    make_account_current do |_account|
      disable_feature(:status_page)
    end
  end

  describe 'POST /api/_/ws/:workspace_id/status-pages' do
    it 'creates a status page successfully with valid payload', testID: 'TC-61788165' do
      headers['Authorization'] = generate_authorization_header(agent)

      post "/api/_/ws/#{workspace.display_id}/status-pages",
           params: valid_payload.to_json,
           headers: headers
      expect(response).to have_http_status(:created)
    end

    context 'with existing status page config' do
      let(:existing_status_page_config) do
        {
          account_id: Account.current.id,
          status_pages: [
            {
              id: 1,
              domain: "localhost-it01.status.#{AppConfig['base_domain'][Rails.env]}",
              name: 'Test Account-IT',
              custom_domain: nil
            }
          ],
          workspace: workspace
        }
      end

      let(:second_status_page_payload) do
        {
          status_page: {
            name: 'Test Account-IT02',
            domain: "localhost-it02.status.#{AppConfig['base_domain'][Rails.env]}",
            private: false
          }
        }
      end

      before do
        make_account_current do |_account|
          Config.status_page = existing_status_page_config
        end
      end

      after do
        make_account_current do |_account|
          Config.destroy_status_page!
        end
      end

      it 'allows to create multiple status pages for a workspace' do
        headers['Authorization'] = generate_authorization_header(agent)

        post "/api/_/ws/#{workspace.display_id}/status-pages",
            params: second_status_page_payload.to_json,
            headers: headers

        expect(response).to have_http_status(:created)
        make_account_current
        expect(Config.status_page_config(workspace)[:status_pages].count).to eq(2)
      end
    end

    it 'returns 403 when user does not have admin permission', testID: 'TC-61788176' do
      headers['Authorization'] = generate_authorization_header(agent_without_access)

      post "/api/_/ws/#{workspace.display_id}/status-pages",
           params: valid_payload.to_json,
           headers: headers

      expect(response).to have_http_status(:forbidden)
    end

    context 'when an agent does not have proper privileges' do
      let(:hr_ws) do
        Account.current.workspaces.create!(
          name: 'HR Workspace',
          state: Workspace::WORKSPACE_STATE[:active],
          template_type: Workspace::TEMPLATE_TYPE[:hr],
          primary: false
        )
      end

      [
        [],
        [:manage_status_page_incidents],
        [:delete_status_page_incidents],
        [:manage_tickets],
        [:manage_status_page_incidents, :delete_status_page_incidents],
        [:manage_status_page_incidents, :manage_tickets],
        [:delete_status_page_incidents, :manage_tickets],
        [:manage_status_page_incidents, :delete_status_page_incidents, :manage_tickets]
      ].each do |privileges|
        it "renders forbidden when user has #{privileges} privileges" do
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: privileges)
          user = add_test_esm_agent(Account.current, { user_roles_attributes: [{ role_id: test_role.id }] })

          headers['Authorization'] = generate_authorization_header(user)
          post "/api/_/ws/#{hr_ws.display_id}/status-pages",
               params: valid_payload.to_json,
               headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end

  describe 'GET /api/_/ws/:workspace_id/status-pages' do
    context 'when an agent does not have proper privileges' do
      let(:hr_ws) do
        Account.current.workspaces.create!(
          name: 'HR Workspace Index',
          state: Workspace::WORKSPACE_STATE[:active],
          template_type: Workspace::TEMPLATE_TYPE[:hr],
          primary: false
        )
      end

      [
        [],
        [:delete_status_page_incidents]
      ].each do |privileges|
        it "renders forbidden when user has #{privileges} privileges" do
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: privileges)
          user = add_test_esm_agent(Account.current, { user_roles_attributes: [{ role_id: test_role.id }] })

          headers['Authorization'] = generate_authorization_header(user)
          get "/api/_/ws/#{hr_ws.display_id}/status-pages", headers: headers

          expect(response).to have_http_status(:forbidden)
        end
      end
    end
  end
end
