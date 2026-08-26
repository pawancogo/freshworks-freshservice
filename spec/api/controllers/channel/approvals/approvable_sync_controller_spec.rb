# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
require(Rails.root.join('components/ticket/spec/helpers/ticket/archival_helper.rb'))
require(Rails.root.join('spec/support/channel/approvals/approvable_sync_helper.rb'))

module Channel
  module Approvals
    RSpec.describe ApprovableSyncController, type: :controller, v2_controller: true do
      include ::Channel::Internal::AuthHelper
      include ApiUsersTestHelper
      include ::Ticket::TicketsTestHelper
      include ControllerTestHelper
      include Itil::ChangeHelper
      include Ticket::ArchivalHelper
      include ::Channel::Approvals::ApprovableSyncHelper

      before do
        setup
        stub_private_api
        @account.make_current
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token_for(iss: 'approvals_service')
      end

      it "should set ticket's approval_status as approved" do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow(controller).to receive(:verify_ticket_permission).and_return(true)
        tkt = create_ticket({ status: 2, ticket_type: 'Service Request' })
        params = approval_chain_request(tkt.id, nil, 1).merge({ version: 'v2', format: :json })
        put :sync_status, params: params
        JSON.parse(response.body)
        assert_response(202)
        expect(tkt.reload.approval_status).to eql(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      end

      it "should set change's approval_status as approved" do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow(controller).to receive(:verify_ticket_permission).and_return(true)
        change = create_change({ status: 1 })
        params = approval_chain_request(change.id, 123, 1, 'Itil::Change').merge({ version: 'v2', format: :json })
        put :sync_status, params: params
        JSON.parse(response.body)
        assert_response(202)
        expect(change.reload.approval_status).to eql(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      end

      it 'skip_workflow_execution should be set true on ticket object when wf_event_id is present in approval_set payload' do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow(controller).to receive(:verify_ticket_permission).and_return(true)
        tkt = create_ticket({ status: 2, ticket_type: 'Service Request' })
        allow_any_instance_of(Itil::Ticket).to receive(:skip_workflow_execution?)
        expect_any_instance_of(Itil::Ticket).to receive(:skip_workflow_execution?).and_return(true)
        params = approval_chain_request(tkt.id, '12345', 1).merge({ version: 'v2', format: :json })
        put :sync_status, params: params
        JSON.parse(response.body)
        assert_response(202)
        expect(tkt.reload.approval_status).to eql(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      end

      it 'skip_workflow_execution should be set false on ticket object when wf_event_id is present but approval_status is cancelled' do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow(controller).to receive(:verify_ticket_permission).and_return(true)
        tkt = create_ticket({ status: 2, ticket_type: 'Service Request' })
        allow_any_instance_of(Itil::Ticket).to receive(:skip_workflow_execution?)
        expect_any_instance_of(Itil::Ticket).to receive(:skip_workflow_execution?).and_return(false)
        params = approval_chain_request(tkt.id, '12345', 3).merge({ version: 'v2', format: :json })
        put :sync_status, params: params
        JSON.parse(response.body)
        assert_response(202)
        expect(tkt.reload.approval_status).to eql(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
      end

      it "should set ticket's approval_status as approved even when approval is not passed in payload" do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow(controller).to receive(:verify_ticket_permission).and_return(true)
        tkt = create_ticket({ status: 2, ticket_type: 'Service Request' })
        params = approval_chain_request(tkt.id, nil, 1).merge({ version: 'v2', format: :json })
        params.delete(:approval)
        put :sync_status, params: params
        JSON.parse(response.body)
        assert_response(202)
        expect(tkt.reload.approval_status).to eql(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
      end

      it "should set ticket's approval_status as approved even when approval is not passed in payload" do
        new_user = add_test_agent(@account)
        allow(User).to receive(:current).and_return(new_user)
        allow(controller).to receive(:verify_ticket_permission).and_return(true)
        params = approval_chain_request(Faker::Number.number(digits: 3), nil, 1).merge({ version: 'v2', format: :json })
        put :sync_status, params: params
        response_body = JSON.parse(response.body)
        expect(response_body).to eql({ 'object_present' => false })
      end

      context 'Post Incident Report (PIR) approvals' do
        before do
          # Enable major incident feature
          @account.clear_account_features_cache
          unless @account.features.major_incident?
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
          end

          # Enable Account context
          allow(Account).to receive(:current).and_return(@account)
        end

        let(:major_incident_ticket) do
          Current::MajorIncident.mim_event!
          create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, status: ::Ticket::TicketField::TicketStatus::RESOLVED)
        end

        let(:pir) do
          FactoryBot.create(:post_incident_report,
                           ticket_id: major_incident_ticket.id,
                           updated_by: @agent.id,
                           workspace_id: major_incident_ticket.workspace_id)
        end

        it "should set PIR's approval_status as approved" do
          # Use existing agent instead of creating new one to avoid MAIL_TYPES issue
          allow(User).to receive(:current).and_return(@agent)
          allow(controller).to receive(:verify_ticket_permission).and_return(true)

          # Ensure PIR exists and is findable
          expect(pir.persisted?).to be true
          expect(Account.current.post_incident_reports.find_by(id: pir.id)).to be_present

          params = approval_chain_request(pir.id, nil, 1, 'Helpdesk::PostIncidentReport').merge({ version: 'v2', format: :json })
          put :sync_status, params: params
          JSON.parse(response.body)
          assert_response(202)
          expect(pir.reload.approval_status).to eq('approved')
        end

        it "should set PIR's approval_status as rejected" do
          new_user = add_test_agent(@account)
          allow(User).to receive(:current).and_return(new_user)
          allow(controller).to receive(:verify_ticket_permission).and_return(true)

          params = approval_chain_request(pir.id, nil, 2, 'Helpdesk::PostIncidentReport').merge({ version: 'v2', format: :json })
          put :sync_status, params: params
          JSON.parse(response.body)
          assert_response(202)
          expect(pir.reload.approval_status).to eq('rejected')
        end

        it "should set PIR's approval_status as cancelled" do
          new_user = add_test_agent(@account)
          allow(User).to receive(:current).and_return(new_user)
          allow(controller).to receive(:verify_ticket_permission).and_return(true)

          params = approval_chain_request(pir.id, nil, 3, 'Helpdesk::PostIncidentReport').merge({ version: 'v2', format: :json })
          put :sync_status, params: params
          JSON.parse(response.body)
          assert_response(202)
          expect(pir.reload.approval_status).to eq('cancelled')
        end

        it 'skip_workflow_execution should be set true on PIR object when wf_event_id is present in approval_set payload' do
          new_user = add_test_agent(@account)
          allow(User).to receive(:current).and_return(new_user)
          allow(controller).to receive(:verify_ticket_permission).and_return(true)

          allow_any_instance_of(Helpdesk::PostIncidentReport).to receive(:skip_workflow_execution?)
          expect_any_instance_of(Helpdesk::PostIncidentReport).to receive(:skip_workflow_execution=).with(true)

          params = approval_chain_request(pir.id, '12345', 1, 'Helpdesk::PostIncidentReport').merge({ version: 'v2', format: :json })
          put :sync_status, params: params
          JSON.parse(response.body)
          assert_response(202)
          expect(pir.reload.approval_status).to eq('approved')
        end

        it 'skip_workflow_execution should not be set when wf_event_id is present but approval_status is cancelled' do
          new_user = add_test_agent(@account)
          allow(User).to receive(:current).and_return(new_user)
          allow(controller).to receive(:verify_ticket_permission).and_return(true)

          allow_any_instance_of(Helpdesk::PostIncidentReport).to receive(:skip_workflow_execution?)
          expect_any_instance_of(Helpdesk::PostIncidentReport).not_to receive(:skip_workflow_execution=).with(true)

          params = approval_chain_request(pir.id, '12345', 3, 'Helpdesk::PostIncidentReport').merge({ version: 'v2', format: :json })
          put :sync_status, params: params
          JSON.parse(response.body)
          assert_response(202)
          expect(pir.reload.approval_status).to eq('cancelled')
        end

        it "should set PIR's approval_status as approved even when approval is not passed in payload" do
          new_user = add_test_agent(@account)
          allow(User).to receive(:current).and_return(new_user)
          allow(controller).to receive(:verify_ticket_permission).and_return(true)

          params = approval_chain_request(pir.id, nil, 1, 'Helpdesk::PostIncidentReport').merge({ version: 'v2', format: :json })
          params.delete(:approval)
          put :sync_status, params: params
          JSON.parse(response.body)
          assert_response(202)
          expect(pir.reload.approval_status).to eq('approved')
        end

        it 'should return object_present: false when PIR is not found' do
          new_user = add_test_agent(@account)
          allow(User).to receive(:current).and_return(new_user)
          allow(controller).to receive(:verify_ticket_permission).and_return(true)

          params = approval_chain_request(Faker::Number.number(digits: 3), nil, 1, 'Helpdesk::PostIncidentReport').merge({ version: 'v2', format: :json })
          put :sync_status, params: params
          response_body = JSON.parse(response.body)
          expect(response_body).to eql({ 'object_present' => false })
        end

        it 'should move PIR state from published to draft when approval status is set to requested' do
          new_user = add_test_agent(@account)
          allow(User).to receive(:current).and_return(new_user)
          allow(controller).to receive(:verify_ticket_permission).and_return(true)

          # Set PIR to published state first
          pir.update(state: :published)
          expect(pir.reload.published?).to be true

          # Send request to set approval status to requested
          requested_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
          params = approval_chain_request(pir.id, nil, requested_status, 'Helpdesk::PostIncidentReport').merge({ version: 'v2', format: :json })
          put :sync_status, params: params
          JSON.parse(response.body)
          assert_response(202)

          # PIR should now be in draft state and have requested approval status
          expect(pir.reload.state).to eq('draft')
          expect(pir.approval_status).to eq('requested')
        end
      end
    end
  end
end
