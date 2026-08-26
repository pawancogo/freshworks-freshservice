# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

module Channel
  module Approvals
    RSpec.describe QueriesController, type: :controller, v2_controller: true do
      include ::Channel::Internal::AuthHelper
      include ApiUsersTestHelper
      include ::Ticket::TicketsTestHelper
      include ControllerTestHelper
      include Itil::ChangeHelper

      before do
        setup
        stub_private_api
        @account.make_current
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token_for(iss: 'approvals_service')
      end

      it 'should query for user with access to ticket' do
        new_user = add_test_agent(@account)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets).and_return(true)
        allow(User).to receive(:current).and_return(new_user)
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [ Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
        get :acl_query, params: controller_params({ parent: 'ticket' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['query']).to include("helpdesk_tickets.workspace_id in ('#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}')")
        expect(response_body['query']).to include("itil_approvals.member_id = #{new_user.id}")
        expect(response_body['query']).to include("itil_approvals.delegatee_id = #{new_user.id}")
      end

      it 'should query for user with restricted access to ticket' do
        new_user = add_test_agent(@account)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets).and_return(true)
        allow(User).to receive(:current).and_return(new_user)
        allow_any_instance_of(User).to(receive(:privileged_workspaces_groups_by_scope).and_return(assigned: ({ ws: ([ Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]) })))
        get :acl_query, params: controller_params({ parent: 'ticket' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['query']).to include("helpdesk_tickets.responder_id = '#{new_user.id}'")
        expect(response_body['query']).to include("itil_approvals.member_id = #{new_user.id}")
        expect(response_body['query']).to include("itil_approvals.delegatee_id = #{new_user.id}")
      end

      it 'should query for user with access to change' do
        new_user = add_test_agent(@account)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_changes).and_return(true)
        allow(User).to receive(:current).and_return(new_user)
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [ Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
        get :acl_query, params: controller_params({ parent: 'change' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['query']).to include("itil_changes.workspace_id in ('#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}')")
        expect(response_body['query']).to include("itil_approvals.member_id = #{new_user.id}")
        expect(response_body['query']).to include("itil_approvals.delegatee_id = #{new_user.id}")
      end

      it 'should query for user with restricted access to change' do
        new_user = add_test_agent(@account)
        allow_any_instance_of(User).to receive(:privilege?).with(:view_changes).and_return(true)
        allow(User).to receive(:current).and_return(new_user)
        allow_any_instance_of(User).to(receive(:privileged_workspaces_groups_by_scope).and_return(assigned: ({ ws: ([ Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]) })))
        get :acl_query, params: controller_params({ parent: 'change' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['query']).to include("itil_changes.owner_id = '#{new_user.id}'")
        expect(response_body['query']).to include("itil_approvals.member_id = #{new_user.id}")
        expect(response_body['query']).to include("itil_approvals.delegatee_id = #{new_user.id}")
      end

      it 'should return only member and delegatee id in query when user does not have access to ticket' do
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_tickets).and_return(false)
        get :acl_query, params: controller_params({ parent: 'ticket' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['query']).to_not include('helpdesk_tickets.workspace_id')
        expect(response_body['query']).to include("itil_approvals.member_id = #{User.current.id}")
        expect(response_body['query']).to include("itil_approvals.delegatee_id = #{User.current.id}")
      end

      it 'should return only member and delegatee id in query when user does not have access to change' do
        allow_any_instance_of(User).to receive(:privilege?).with(:view_changes).and_return(false)
        get :acl_query, params: controller_params({ parent: 'change' })[:params]
        response_body = JSON.parse(response.body)
        expect(response_body['query']).to_not include('helpdesk_tickets.workspace_id')
        expect(response_body['query']).to include("itil_approvals.member_id = #{User.current.id}")
        expect(response_body['query']).to include("itil_approvals.delegatee_id = #{User.current.id}")
      end
    end
  end
end
