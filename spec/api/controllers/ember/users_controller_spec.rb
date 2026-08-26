require 'spec_helper'

module Ember
  RSpec.describe UsersController, :type => :controller, v2_controller: true do
    include ControllerTestHelper

    before do
      setup
      @sd_agent_role = @account.roles.find_by(name: 'IT Agent')
    end

    it "user check" do
      user = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      id, email = user.id, user.email
      get(:show, params: controller_params(id: id, format: :json, email: email)[:params])
      assert_response(200)
      user_response = JSON.parse(response.body)
      expect(id).to(eq(user_response["user"]["id"]))
      expect(email).to(eq(user_response["user"]["primary_email"]))
    end

    # FS-193329: ember/user#show is now reachable by agents holding the
    # manage_tickets privilege (in addition to the existing view_contacts
    # mapping) so the requester-info widget can resolve the Reporting Manager
    # name for ticket-handling agents on roles that omit view_contacts.
    context 'FS-193329 — manage_tickets privilege grants access to show' do
      it 'returns 200 for an agent whose role only has manage_tickets (no view_contacts)' do
        # Classification: High Importance
        # Type: Happy Path
        # Scenario: Agent with manage_tickets but without view_contacts can fetch a user via ember/user#show
        # Impact: Restores Reporting Manager visibility in ticket details for agents on Tickets-only custom roles
        target_user = add_test_agent(@account, role: @sd_agent_role.id)
        role_with_manage_tickets_only = create_role(
          name: Faker::Lorem.characters(number: 30),
          privilege_list: %w[manage_tickets edit_ticket_properties]
        )
        priv_agent = add_test_agent(@account, role: role_with_manage_tickets_only.id)
        login_as(priv_agent)
        get(:show, params: controller_params(id: target_user.id, format: :json)[:params])
        assert_response(200)
        user_response = JSON.parse(response.body)
        expect(target_user.id).to(eq(user_response['user']['id']))
      end

      it 'denies access for an agent whose role has neither manage_tickets nor view_contacts' do
        # Classification: High Importance
        # Type: Edge Case
        # Scenario: Agent missing both privileges still hits the privilege gate (negative gate intact)
        # Impact: Confirms the widened mapping does not expose the endpoint to roles that should not have it
        target_user = add_test_agent(@account, role: @sd_agent_role.id)
        role_without_relevant_privileges = create_role(
          name: Faker::Lorem.characters(number: 30),
          privilege_list: %w[view_reports]
        )
        unprivileged_agent = add_test_agent(@account, role: role_without_relevant_privileges.id)
        login_as(unprivileged_agent)
        get(:show, params: controller_params(id: target_user.id, format: :json)[:params])
        assert_response(403)
      end

      it 'denies access for non-agent (requester / customer) sessions' do
        # Classification: High Importance
        # Type: Edge Case
        # Scenario: A non-agent session is blocked by access_check#customer? guard regardless of the privilege mapping
        # Impact: Confirms requester / portal sessions cannot enumerate user records via the widened mapping
        target_user = add_test_agent(@account, role: @sd_agent_role.id)
        requester = add_new_user(@account)
        login_as(requester)
        get(:show, params: controller_params(id: target_user.id, format: :json)[:params])
        assert_response(403)
      end
    end

  end
end
