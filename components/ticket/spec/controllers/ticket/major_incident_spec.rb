# frozen_string_literal: true
require 'sidekiq/testing'
require_relative '../../spec_helper'
module Ticket
  RSpec.describe TicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include ::TicketHelper
    include ::Ticket::TicketsTestHelper
    include WorkspacesHelper
    include WorkspaceTestHelper

    setup :activate_authlogic

    before { setup }
    before(:each) { stub_private_api }
    before { allow(controller).to receive(:private_api?).and_return(true) }
    before { allow(controller).to receive(:public_api?).and_return(false) }

    it 'promote to mi when mi feature disabled should raise error' do
      agent = create_dummy_customer
      log_in(agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      @account.features.major_incident.destroy
      ticket = create_ticket(ticket_type: (TicketConstants::INCIDENT))
      put(:promote_to_mi, controller_params(id: ticket.display_id))
      assert_response(403)
      expect(TicketConstants::INCIDENT).to(eq(ticket.reload.ticket_type))
    end

    it 'promote to mi with sr should raise error' do
      @account.features.major_incident.create
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_promote))
      put(:promote_to_mi, controller_params(id: ticket.display_id))
      assert_response(400)
      expected_response = { description: 'Validation failed', errors: ([{ field: 'ticket_type', message: 'Cannot promote Service Request as Major Incident.', code: 'invalid_mi_action' }]) }
      match_json(expected_response)
      expect(TicketConstants::SERVICE_REQUEST).to(eq(ticket.reload.ticket_type))
    end

    it 'demote mi when mi feature disabled should raise error' do
      agent = create_dummy_customer
      log_in(agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      @account.features.major_incident.create
      Current::MajorIncident.mim_event!
      ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
      @account.features.major_incident.destroy if @account.features.major_incident?
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_demote))
      put(:demote_mi, controller_params(id: ticket.display_id))
      assert_response(403)
      expect(TicketConstants::MAJOR_INCIDENT).to(eq(ticket.reload.ticket_type))
    end

    it 'demote mi with sr should raise error' do
      @account.features.major_incident.create
      ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_demote))
      put(:demote_mi, controller_params(id: ticket.display_id))
      assert_response(400)
      expected_response = { description: 'Validation failed', errors: ([{ field: 'ticket_type', message: 'Cannot demote Service Request as Incident.', code: 'invalid_mi_action' }]) }
      match_json(expected_response)
      expect(TicketConstants::SERVICE_REQUEST).to(eq(ticket.reload.ticket_type))
    end

    it 'demote mi with inc should raise error' do
      @account.features.major_incident.create
      ticket = create_ticket(ticket_type: (TicketConstants::INCIDENT))
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_demote))
      put(:demote_mi, controller_params(id: ticket.display_id))
      assert_response(400)
      expected_response = { description: 'Validation failed', errors: ([{ field: 'ticket_type', message: 'Cannot demote Incident as Incident.', code: 'invalid_mi_action' }]) }
      match_json(expected_response)
      expect(TicketConstants::INCIDENT).to(eq(ticket.reload.ticket_type))
    end

    it 'demote mi when ticket not active raise error' do
      @account.features.major_incident.create
      Current::MajorIncident.mim_event!
      ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT), status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed'))
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_demote))
      put(:demote_mi, controller_params(id: ticket.display_id))
      assert_response(400)
      expected_response = { description: 'Validation failed', errors: ([{ field: 'ticket_type', message: 'Cannot promote/demote inactive ticket.', code: 'invalid_ticket_action' }]) }
      match_json(expected_response)
      expect(TicketConstants::MAJOR_INCIDENT).to(eq(ticket.reload.ticket_type))
    end

    it 'demote mi should demote when ticket is deleted raise error' do
      @account.features.major_incident.create
      Current::MajorIncident.mim_event!
      ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT), deleted: true)
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_demote))
      put(:demote_mi, controller_params(id: ticket.display_id))
      assert_response(400)
      expected_response = { description: 'Validation failed', errors: ([{ field: 'ticket_type', message: 'Cannot promote/demote deleted ticket.', code: 'invalid_ticket_action' }]) }
      match_json(expected_response)
      expect(TicketConstants::MAJOR_INCIDENT).to(eq(ticket.reload.ticket_type))
    end

    it 'demote mi should demote when ticket is marked as spam raise error' do
      @account.features.major_incident.create
      Current::MajorIncident.mim_event!
      ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT), spam: true)
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_demote))
      put(:demote_mi, controller_params(id: ticket.display_id))
      assert_response(400)
      expected_response = { description: 'Validation failed', errors: ([{ field: 'ticket_type', message: 'Cannot promote/demote spam ticket.', code: 'invalid_ticket_action' }]) }
      match_json(expected_response)
      expect(TicketConstants::MAJOR_INCIDENT).to(eq(ticket.reload.ticket_type))
    end

    it 'demote mi should demote' do
      @account.features.major_incident.create
      Current::MajorIncident.mim_event!
      ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_demote))
      put(:demote_mi, controller_params(id: ticket.display_id))
      assert_response(200)
      expect(TicketConstants::INCIDENT).to(eq(ticket.reload.ticket_type))
      expect(parsed_response['id']).to eq(ticket.display_id)
      expect(parsed_response['ticket_type']).to eq(TicketConstants::INCIDENT)
      expect(parsed_response).to have_key('human_display_id')
    end

    it 'promote to mi without privileges should raise error' do
      ticket = create_ticket(ticket_type: (TicketConstants::INCIDENT))
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_demote))
      @account.features.major_incident.create
      put(:promote_to_mi, controller_params(id: ticket.display_id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end

    it 'demote mi without privileges should raise error' do
      @account.features.major_incident.create
      Current::MajorIncident.mim_event!
      ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create))
      put(:demote_mi, controller_params(id: ticket.display_id))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end

    it 'create mi without privileges should raise error' do
      @account.features.major_incident.create
      params = ticket_params_hash(options: ({ type: (TicketConstants::MAJOR_INCIDENT) }))
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_demote))
      post(:create, construct_params({}, params))
      assert_response(403)
      match_json(request_error_pattern(:access_denied))
    end

    it 'create mi when mi feature disabled should raise error' do
      agent = create_dummy_customer
      log_in(agent)
      allow_any_instance_of(described_class).to receive(:api_current_user).and_return(agent)
      @account.features.major_incident.destroy if @account.features.major_incident?
      params = ticket_params_hash(options: ({ type: (TicketConstants::MAJOR_INCIDENT) }))
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create))
      post(:create, construct_params({}, params))
      assert_response(403)
    end

    it 'create mi should raise feature missing error' do
      @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_promote mi_demote))
      @account.features.major_incident.destroy
      params = ticket_params_hash(options: ({ type: (TicketConstants::MAJOR_INCIDENT) }))
      post(:create, construct_params({}, params))
      assert_response(403)
      match_json(request_error_pattern(:require_feature, feature: 'Major Incident'))
    end

    context 'when private_api? is false for promote/demote API' do
      before { allow(controller).to receive(:private_api?).and_return(false) }
      before { allow(controller).to receive(:public_api?).and_return(true) }
      before { @account.features.major_incident.create }
      before { @request.env['HTTP_AUTHORIZATION'] = user_with_assigned_ticket_privilege(%w(manage_tickets mi_create mi_promote mi_demote)) }

      it 'promote incident type to Major Incident' do
        ticket = create_ticket(ticket_type: (TicketConstants::INCIDENT))
        expect(Ticket::TicketBlueprint).to receive(:render_as_hash)
          .with(ticket, hash_including(view: :public_api_create_and_update, root: :ticket))
          .once.and_call_original
        allow(Ticket::TicketBlueprint).to receive(:render_as_hash).and_call_original

        expect(controller).to receive(:blueprinter_options).and_call_original
        allow(controller).to receive(:current_action?).and_call_original
        expect(controller).to receive(:current_action?).with('promote_to_mi').and_return(true)
        allow(controller).to receive(:get_load_associations).and_return({ custom_fields: true })
        expect(ticket).to receive(:reload).and_call_original

        put(:promote_to_mi, params: controller_params(id: ticket.display_id)[:params].merge(
          wrap_cname(type: TicketConstants::MAJOR_INCIDENT)
        ))
        assert_response(200)
        expect(TicketConstants::MAJOR_INCIDENT).to(eq(ticket.reload.ticket_type))
        expect(parsed_response['ticket']['id']).to eq(ticket.display_id)
        expect(parsed_response['ticket']['type']).to eq(TicketConstants::MAJOR_INCIDENT)
        expect(parsed_response['ticket']).not_to have_key('human_display_id')
        # Ensure custom_fields key is present and not an empty dict
        expect(parsed_response['ticket']).to have_key('custom_fields')
        expect(parsed_response['ticket']['custom_fields']).not_to eq({})
      end

      it 'promote throws error when ticket_type is not passed' do
        ticket = create_ticket(ticket_type: (TicketConstants::INCIDENT))
        put(:promote_to_mi, params: controller_params(id: ticket.display_id)[:params].merge(
          wrap_cname({})
        ))
        assert_response(400)
        expect(ticket.reload.ticket_type).not_to eq(TicketConstants::MAJOR_INCIDENT)
      end

      it 'promote throws error when ticket_type is already of major incident type' do
        @account.features.major_incident.create
        Current::MajorIncident.mim_event!
        ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
        put(:promote_to_mi, params: controller_params(id: ticket.display_id)[:params].merge(
          wrap_cname(type: TicketConstants::MAJOR_INCIDENT)
        ))
        assert_response(400)
      end

      it 'promote throws error when ticket_type is not of incident type' do
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        put(:promote_to_mi, params: controller_params(id: ticket.display_id)[:params].merge(
          wrap_cname(type: TicketConstants::MAJOR_INCIDENT)
        ))
        assert_response(400)
      end

      it 'demotes major incident type to Incident' do
        @account.features.major_incident.create
        Current::MajorIncident.mim_event!
        ticket = create_ticket(ticket_type: (TicketConstants::MAJOR_INCIDENT))
        expect(Ticket::TicketBlueprint).to receive(:render_as_hash)
          .with(ticket, hash_including(view: :public_api_create_and_update, root: :ticket))
          .once.and_call_original
        allow(Ticket::TicketBlueprint).to receive(:render_as_hash).and_call_original

        expect(controller).to receive(:blueprinter_options).and_call_original
        allow(controller).to receive(:current_action?).and_call_original
        expect(controller).to receive(:current_action?).with('demote_mi').and_return(true)
        allow(controller).to receive(:get_load_associations).and_return({ custom_fields: true })
        expect(ticket).to receive(:reload).and_call_original

        put(:demote_mi, params: controller_params(id: ticket.display_id)[:params].merge(
          wrap_cname(type: TicketConstants::INCIDENT)
        ))
        assert_response(200)
        expect(TicketConstants::INCIDENT).to(eq(ticket.reload.ticket_type))
        expect(parsed_response['ticket']['id']).to eq(ticket.display_id)
        expect(parsed_response['ticket']['type']).to eq(TicketConstants::INCIDENT)
        expect(parsed_response['ticket']).not_to have_key('human_display_id')
        expect(parsed_response['ticket']).to have_key('custom_fields')
        expect(parsed_response['ticket']['custom_fields']).not_to eq({})
      end

      it 'demotes throws error when ticket_type is already of incident type' do
        ticket = create_ticket(ticket_type: (TicketConstants::INCIDENT))
        put(:demote_mi, params: controller_params(id: ticket.display_id)[:params].merge(
          wrap_cname(type: TicketConstants::INCIDENT)
        ))
        assert_response(400)
      end

      it 'demotes throws error when ticket_type is not of incident type' do
        ticket = create_ticket(ticket_type: (TicketConstants::SERVICE_REQUEST))
        put(:demote_mi, params: controller_params(id: ticket.display_id)[:params].merge(
          wrap_cname(type: TicketConstants::INCIDENT)
        ))
        assert_response(400)
      end
    end

    context 'when MI ticket has an associated PIR' do
      before do
        unless @account.features.major_incident?
          Sidekiq::Testing.inline! do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            @account.features.major_incident.create
          end
        end
        allow(CloudAdapter::Storage).to receive(:store)
      end

      let(:ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
      end

      after { @account.features.major_incident.destroy }

      it 'responds with PIR display_id in response' do
        pir = FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
        get :show, controller_params(id: ticket.display_id)
        expect(response).to have_http_status(:ok)
        expect(parsed_response['ticket']['post_incident_report_id']).to eq(pir.display_id)
      end
    end

    describe '#restore' do
      before do
        unless @account.features.major_incident?
          Sidekiq::Testing.inline! do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            @account.features.major_incident.create
          end
        end
      end

      let!(:ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, deleted: true)
      end

      after { @account.features.major_incident.destroy }

      context 'when MI feature is not present' do
        before do
          @account.features.major_incident.destroy
        end

        it 'should not allow restoring MI tickets' do
          put :restore, construct_params({ id: ticket.display_id })
          expect(response).to have_http_status(:forbidden)
          expect(ticket.reload.deleted).to be_truthy
          expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern(:require_feature, feature: 'Major Incident'))
        end
      end

      context 'when MI feature is present' do
        context 'when MI ticket type is enabled' do
          it 'should allow restoring MI tickets' do
            put :restore, construct_params({ id: ticket.display_id })
            expect(response).to have_http_status(:no_content)
            expect(ticket.reload.deleted).to be_falsey
          end
        end

        context 'when MI ticket type is disabled' do
          before do
            @account.features.major_incident.destroy

            allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
            allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
            unless @account.features.major_incident?
              Sidekiq::Testing.inline! do
                allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
                @account.features.major_incident.create
              end
            end
            add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets delete_ticket], workspace_display_id: Workspace.primary_workspace_display_id})
            default_ticket_type = @account.ticket_fields.find_by(field_type: 'default_ticket_type')

            allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
            allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return(default_ticket_type.picklist_values.select { |tt| tt.value != TicketConstants::MAJOR_INCIDENT })
            allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(default_ticket_type.picklist_values.select { |tt| tt.value != TicketConstants::MAJOR_INCIDENT })
          end

          let!(:mi_ticket) do
            Current::MajorIncident.mim_event!
            create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, deleted: true, workspace_id: Workspace.primary_workspace_display_id)
          end

          after do
            @account.features.major_incident.destroy

          end

          it 'should allow restoring MI tickets' do
            Workspace.primary_workspace.make_current
            put :restore, construct_params({ id: mi_ticket.display_id })
            expect(response).to have_http_status(:no_content)
            expect(mi_ticket.reload.deleted).to be_falsey
          end
        end
      end
    end

    describe '#esm_create' do
      context 'when MI feature is present' do
        context 'when MI ticket type is enabled' do
          before do
            @account.features.major_incident.destroy

            allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
            allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
            unless @account.features.major_incident?
              Sidekiq::Testing.inline! do
                allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
                @account.features.major_incident.create
              end
            end
            add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets delete_ticket], workspace_display_id: Workspace.primary_workspace_display_id})
            default_ticket_type = @account.ticket_fields.find_by(field_type: 'default_ticket_type')

            allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
            allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return(default_ticket_type.picklist_values)
            allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(default_ticket_type.picklist_values)
          end

          after do
            @account.features.major_incident.destroy

          end

          it 'should allow creating MI tickets with business_impact custom field' do
            Workspace.primary_workspace.make_current
            params = ticket_params_hash
            params[:custom_fields]['business_impact'] = 'test'
            post :create, construct_params({}, params)
            assert_response(201)
            expect(parsed_response['ticket']['custom_fields']['business_impact']).to eq(params[:custom_fields]['business_impact'])
          end
        end
      end
    end

    describe '#restore_multiple (a.k.a. bulk restore)' do
      before do
        unless @account.features.major_incident?
          Sidekiq::Testing.inline! do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            @account.features.major_incident.create
          end
        end
      end

      let!(:mi_ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, deleted: true)
      end

      let!(:ticket) { create_ticket(ticket_type: TicketConstants::INCIDENT, deleted: true) }

      after { @account.features.major_incident.destroy }

      context 'when MI feature is not present' do
        before do
          @account.features.major_incident.destroy
        end

        it 'should not restore MI tickets' do
          ticket_display_ids = [mi_ticket.display_id, ticket.display_id]
          put :restore_multiple, construct_params({ ids: ticket_display_ids })
          expect(response).to have_http_status(:no_content)
        end
      end

      context 'when MI feature is present' do
        it 'should allow restoring MI tickets' do
          ticket_display_ids = [mi_ticket.display_id, ticket.display_id]
          put :restore_multiple, construct_params({ ids: ticket_display_ids })
          expect(response).to have_http_status(:no_content)
        end
      end
    end

    describe 'major incident action' do
      before do
        @group_a = create_group(@account, {ticket_assign_type: 1, name: 'Group A'})
        mi_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets, :mi_create, :mi_promote, :mi_demote])
        group_view_agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.current.display_id, observer_of: [], member_of: [@group_a.id], roles: ([{ role_id: mi_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }]) }]))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(group_view_agent.single_access_token, 'X')
      end

      context 'promote' do
        it 'should raise error if the agent is not a part of ticket assigned group', major_incident: true do
          Current::MajorIncident.mim_event!
          group_b = create_group(@account, {ticket_assign_type: 1, name: 'Group B'})
          inc_ticket = create_ticket({ticket_type: TicketConstants::INCIDENT}, group_b)
          put(:promote_to_mi, controller_params(id: inc_ticket.display_id))
          expect(response.status).to(eq(403))
          expected_response = { 'code' => 'access_denied', 'message' => 'You are not authorized to perform this action.' }
          expect(JSON.parse(response.body)).to eq(expected_response)
          inc_ticket.reload
          expect(inc_ticket.ticket_type).to eq(TicketConstants::INCIDENT)
        end

        it 'should promote if the agent is part of ticket assigned group', major_incident: true do
          Current::MajorIncident.mim_event!
          inc_ticket = create_ticket({ticket_type: TicketConstants::INCIDENT}, @group_a)
          allow(Ticket::PromoteDemoteBlueprint).to receive(:render_as_hash).and_call_original
          put(:promote_to_mi, controller_params(id: inc_ticket.display_id))
          expect(response.status).to(eq(200))
          inc_ticket.reload
          expect(inc_ticket.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
          expect(parsed_response['id']).to eq(inc_ticket.display_id)
          expect(parsed_response['ticket_type']).to eq(TicketConstants::MAJOR_INCIDENT)
          expect(parsed_response).to have_key('human_display_id')
        end

        it 'should fail to update ticket type' do
          Current::MajorIncident.mim_event!
          inc_ticket = create_ticket({ticket_type: TicketConstants::INCIDENT}, @group_a)
          allow(inc_ticket).to receive(:set_bh_policy).and_return(nil)
          inc_ticket.priority = 7
          inc_ticket.save(validate: false)
          put(:promote_to_mi, params: controller_params(id: inc_ticket.display_id)[:params])
          inc_ticket.reload
          expect(response.status).to eq(400)
          expect(JSON.parse(response.body)['errors'][0]['message']).to eq('should be a valid priority')
          expect(inc_ticket.ticket_type).to eq(TicketConstants::INCIDENT)
        end
      end

      context 'demote' do
        it 'should raise error if the agent is not a part of ticket assigned group', major_incident: true do
          Current::MajorIncident.mim_event!
          group_b = create_group(@account, {ticket_assign_type: 1, name: 'Group B'})
          mi_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, group: group_b)
          put(:demote_mi, controller_params(id: mi_ticket.display_id))
          expect(response.status).to(eq(403))
          expected_response = { 'code' => 'access_denied', 'message' => 'You are not authorized to perform this action.' }
          expect(JSON.parse(response.body)).to eq(expected_response)
          mi_ticket.reload
          expect(mi_ticket.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
        end

        it 'should demote if the agent is part of ticket assigned group', major_incident: true do
          Current::MajorIncident.mim_event!
          mi_ticket = create_ticket({ticket_type: TicketConstants::MAJOR_INCIDENT}, @group_a)
          allow(Ticket::PromoteDemoteBlueprint).to receive(:render_as_hash).and_call_original
          put(:demote_mi, controller_params(id: mi_ticket.display_id))
          expect(response.status).to(eq(200))
          mi_ticket.reload
          expect(mi_ticket.ticket_type).to eq(TicketConstants::INCIDENT)
          expect(parsed_response['id']).to eq(mi_ticket.display_id)
          expect(parsed_response['ticket_type']).to eq(TicketConstants::INCIDENT)
          expect(parsed_response).to have_key('human_display_id')
        end

        it 'should fail to demote if ticket update fails' do
          Current::MajorIncident.mim_event!
          mi_ticket = create_ticket({ticket_type: TicketConstants::MAJOR_INCIDENT}, @group_a)
          mi_ticket.priority = 7
          allow(mi_ticket).to receive(:set_bh_policy).and_return(nil)
          mi_ticket.save(validate: false)
          put(:demote_mi, params: controller_params(id: mi_ticket.display_id)[:params])
          expect(response.status).to(eq(400))
          mi_ticket.reload
          expect(JSON.parse(response.body)['errors'][0]['message']).to eq('should be a valid priority')
          expect(mi_ticket.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
        end
      end
    end

    private

    # MI:ESM
    # def test_create_mi_in_esm_account_when_type_not_found_raise_error
    #   enable_esm
    #   @account.features.major_incident.destroy if @account.features.major_incident?
    #   tt = @account.ticket_types_from_cache
    #   @account.features.major_incident.create
    #   params = { email: Faker::Internet.email, status: Helpdesk::TicketStatus::DEFAULT_STATUSES.key('Closed'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium], subject: Faker::Name.name, description: Faker::Lorem.paragraph }
    #   params['type'] = TicketConstants::MAJOR_INCIDENT
    #   allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return(tt)
    #   post :create, construct_params({}, params)
    #   assert_response 403
    #   expected_response = {
    #     'code': 'Major incident type disabled.',
    #     'message': 'Major incident type disabled.'
    #   }
    #   match_json(expected_response)
    # ensure
    #
    #   @account.features.major_incident.destroy
    # end
    def ticket_params_hash(options: {})
      subject = Faker::Lorem.words(number: 10).join(' ')
      description = Faker::Lorem.paragraph
      email = Faker::Internet.email
      tags = [Faker::Name.name, Faker::Name.name]
      @create_group ||= create_group_with_agents(@account, agent_list: ([@agent.id]))
      params_hash = { email: email, description: description, subject: subject, priority: 2, status: 2, type: ((options[:type] or 'Incident')), responder_id: @agent.id, source: 1, tags: tags, due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601, group_id: @create_group.id, custom_fields: ({}) }
      params_hash
    end

    def wrap_cname(params = {})
      { ticket: params }
    end

    def user_with_assigned_ticket_privilege(p_list = ['manage_tickets'])
      role = create_role(name: Faker::Name.name, privilege_list: p_list, modules_scope: ({ assigned_tickets: 2 }))
      user = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: ([role.id]))
      ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
    end
  end
end
