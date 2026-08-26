# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
require(Rails.root.join('components/ticket/spec/helpers/ticket/archival_helper.rb'))

module Channel
  module Approvals
    RSpec.describe ApprovablePermissionsController, type: :controller, v2_controller: true do
      include ::Channel::Internal::AuthHelper
      include ApiUsersTestHelper
      include ::Ticket::TicketsTestHelper
      include ControllerTestHelper
      include Itil::ChangeHelper
      include Ticket::ArchivalHelper

      let(:test_ticket) { create_ticket({ status: 2, ticket_type: 'Service Request' }) }
      let(:test_change) { create_change({ status: 1 }) }
      let(:journey_request_activity_id) { 10_001 }
      let(:journey_request_activity) do
        JourneyRequestActivity.new(
          id: journey_request_activity_id,
          account_id: @account.id,
          workspace_id: @account.workspaces.primary_workspace.display_id,
          journey_request_id: 100,
          title: 'Test Activity',
          status: 'in_progress'
        )
      end

      def journey_channel_stub_body(endpoint, path_params, jra_attrs, journey_attrs)
        case endpoint
        when :get_journey_request_activity_by_ids
          ids = Array(path_params[:ids]).flatten
          { 'journey_request_activities' => ids.map { |id| jra_attrs.merge('id' => id.to_i) } }
        when :get_journey_request_by_display_ids
          { 'journey_requests' => [journey_attrs] }
        end
      end

      def stub_journey_channel_api(approvable_id: 1001, jra_approval_status: 0)
        jra_attrs = {
          'id' => approvable_id,
          'account_id' => @account.id,
          'journey_request_id' => 100,
          'title' => 'Journey Activity',
          'status' => 'in_progress',
          'approval_status' => jra_approval_status
        }
        journey_attrs = {
          'id' => 100,
          'account_id' => @account.id,
          'display_id' => 100,
          'workspace_id' => 2,
          'title' => 'Journey',
          'status' => 'in_progress'
        }
        # :: prefix required: nested under Channel::Approvals, bare Journeys:: resolves to Channel::Journeys::
        allow(::Journeys::ApiHelper).to receive(:perform_api_call).and_wrap_original do |meth, endpoint, path_params, *rest|
          body = journey_channel_stub_body(endpoint, path_params, jra_attrs, journey_attrs)
          if body
            double(code: 200, body: body.to_json)
          else
            meth.call(endpoint, path_params, *rest)
          end
        end
      end

      before do
        setup
        stub_private_api
        @account.make_current
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token_for(iss: 'approvals_service')
      end

      it 'should check permission for ticket with access' do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow(controller).to receive(:verify_ticket_permission).and_return(true)
        get :approvable_permission, params: controller_params({ parent_id: test_ticket.id, parent: 'ticket' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['id'].to_i).to eql(test_ticket.id)
        expect(response_body['approvable']['object_present']).to be_truthy
        expect(response_body['approvable']['permissible']).to be_truthy
      end

      it 'should check permission for ticket without access' do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow(controller).to receive(:verify_ticket_permission).and_return(false)
        get :approvable_permission, params: controller_params({ parent_id: test_ticket.id, parent: 'ticket' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['id'].to_i).to eql(test_ticket.id)
        expect(response_body['approvable']['object_present']).to be_truthy
        expect(response_body['approvable']['permissible']).to_not be_truthy
      end

      it 'should check permission for ticket which does not exist' do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        get :approvable_permission, params: controller_params({ parent_id: Faker::Number.number(digits: 3), parent: 'ticket' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['object_present']).to_not be_truthy
      end

      it 'should check permission for change with access' do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(true)
        get :approvable_permission, params: controller_params({ parent_id: test_change.id, parent: 'change' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['id'].to_i).to eql(test_change.id)
        expect(response_body['approvable']['object_present']).to be_truthy
        expect(response_body['approvable']['permissible']).to be_truthy
      end

      it 'should check permission for change without access' do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(false)
        get :approvable_permission, params: controller_params({ parent_id: test_change.id, parent: 'change' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['id'].to_i).to eql(test_change.id)
        expect(response_body['approvable']['object_present']).to be_truthy
        expect(response_body['approvable']['permissible']).to_not be_truthy
      end

      it 'should check permission for change which does not exist' do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow_any_instance_of(User).to receive(:has_change_permission?).and_return(false)
        get :approvable_permission, params: controller_params({ parent_id: Faker::Number.number(digits: 3), parent: 'change' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['object_present']).to_not be_truthy
      end

      it 'should check permission for journey_request_activity with access' do
        stub_journey_channel_api(approvable_id: journey_request_activity_id)
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        # Journey IAM payload calls privilege? for each key in journey_service_privileges.yml (e.g. :view_journeys) before our action runs.
        allow(new_user).to receive(:privilege?).and_wrap_original do |meth, *args, **kwargs|
          priv, obj = args[0], args[1]
          if priv == :view_journey_requests && obj.is_a?(JourneyRequestActivity) && obj.id.to_i == journey_request_activity_id
            true
          else
            meth.call(*args, **kwargs)
          end
        end
        get :approvable_permission, params: controller_params({ parent_id: journey_request_activity_id, parent: 'journey_request_activity' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['id'].to_i).to eq(journey_request_activity_id)
        expect(response_body['approvable']['object_present']).to be_truthy
        expect(response_body['approvable']['permissible']).to be_truthy
      end

      it 'should check permission for journey_request_activity without access' do
        stub_journey_channel_api(approvable_id: journey_request_activity_id)
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        # Journey IAM payload calls privilege? for each key in journey_service_privileges.yml (e.g. :view_journeys) before our action runs.
        allow(new_user).to receive(:privilege?).and_wrap_original do |meth, *args, **kwargs|
          priv, obj = args[0], args[1]
          if priv == :view_journey_requests && obj.is_a?(JourneyRequestActivity) && obj.id.to_i == journey_request_activity_id
            false
          else
            meth.call(*args, **kwargs)
          end
        end
        get :approvable_permission, params: controller_params({ parent_id: journey_request_activity_id, parent: 'journey_request_activity' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['id'].to_i).to eq(journey_request_activity_id)
        expect(response_body['approvable']['object_present']).to be_truthy
        expect(response_body['approvable']['permissible']).to_not be_truthy
      end

      it 'should check permission for journey_request_activity which does not exist' do
        journey_activities_relation = instance_double(ActiveRecord::Relation)
        allow(@account).to receive(:journey_request_activities).and_return(journey_activities_relation)
        allow(journey_activities_relation).to receive(:find_by).and_return(nil)
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        get :approvable_permission, params: controller_params({ parent_id: Faker::Number.number(digits: 5), parent: 'journey_request_activity' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['object_present']).to_not be_truthy
      end

      it 'should check permission for archived ticket with access' do
        allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        test_tkt = create_ticket({ ticket_type: 'Service Request', status: 5 })
        stub_archived_lego_record
        allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
        allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
        allow_any_instance_of(Lego::ArchivedRecord).to receive(:delete).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        Archive::TicketWorker.new.perform(test_tkt.id)
        arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
        expect(arch_ticket).not_to be_nil
        archival_object = Helpdesk::Archived::Ticket.get_sudo_archived_object(arch_ticket)
        allow(controller).to receive(:fetch_archived_entity_by_ticket_id).and_return(archival_object)
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow(controller).to receive(:verify_ticket_permission).and_return(true)
        get :approvable_permission, params: controller_params({ parent_id: arch_ticket.id, parent: 'archived_ticket' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['id'].to_i).to eql(arch_ticket.id)
        expect(response_body['approvable']['object_present']).to be_truthy
        expect(response_body['approvable']['permissible']).to be_truthy
      end

      it 'should check permission for archived ticket without access' do
        allow(Config).to receive(:archival).and_return(Config.new({ config: { archive_ticket_after: 0 }}))
        allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
        test_tkt = create_ticket({ ticket_type: 'Service Request', status: 5 })
        stub_archived_lego_record
        allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
        allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
        allow_any_instance_of(Lego::ArchivedRecord).to receive(:delete).and_return(true)
        allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return('http://test_avatar_url.com')
        Archive::TicketWorker.new.perform(test_tkt.id)
        arch_ticket = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
        expect(arch_ticket).not_to be_nil
        archival_object = Helpdesk::Archived::Ticket.get_sudo_archived_object(arch_ticket)
        allow(controller).to receive(:fetch_archived_entity_by_ticket_id).and_return(archival_object)
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow(controller).to receive(:verify_ticket_permission).and_return(false)
        get :approvable_permission, params: controller_params({ parent_id: arch_ticket.id, parent: 'archived_ticket' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['id'].to_i).to eql(arch_ticket.id)
        expect(response_body['approvable']['object_present']).to be_truthy
        expect(response_body['approvable']['permissible']).to_not be_truthy
      end

      it 'should check permission for archived ticket which does not exist' do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        get :approvable_permission, params: controller_params({ parent_id: Faker::Number.number(digits: 3), parent: 'archived_ticket' })[:params]
        response_body = JSON.parse(response.body)
        assert_response(200)
        expect(response_body['approvable']['object_present']).to_not be_truthy
      end
    end
  end
end
