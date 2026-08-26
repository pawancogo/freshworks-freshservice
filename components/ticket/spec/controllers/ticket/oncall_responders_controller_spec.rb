# frozen_string_literal: true

require_relative '../../spec_helper'

module Ticket
  RSpec.describe OncallRespondersController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsTestHelper)
    include WorkspacesHelper

    before do
      setup
      @account.features.oncall_scheduling.create
      @agent.make_current
      @ticket = create_ticket
      @ocs_group = create_group_with_agents(@account, ocs_schedule_id: 1, agent_ids: ([@agent.id]))
    end
    after do
      @ticket.destroy
      @ocs_group.destroy
      @account.features.oncall_scheduling.destroy
    end
    it('create with invalid ticket id') do
      params = { group_ids: ([@ocs_group.id]) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: invalid_ticket_display_id), false))
      assert_response(404)
    end
    it('create without group ids') do
      post(:create, controller_params(wrap_cname({group_ids: {x:5}}).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(400)
      response_body = parse_response(@response.body)
      expect('invalid_field').to(eq(response_body['errors'][0]['code']))
      expect('group_ids').to(eq(response_body['errors'][0]['field']))
      expect('Unexpected/invalid field in request').to(eq(response_body['errors'][0]['message']))
    end
    it('create without group ids and user_ids') do
      post(:create, controller_params(wrap_cname({}).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(400)
      response_body = parse_response(@response.body)
      expect('invalid_value').to(eq(response_body['errors'][0]['code']))
      expect('group_ids').to(eq(response_body['errors'][0]['field']))
      expect('Bad Request').to(eq(response_body['errors'][0]['message']))
    end
    it('create with invalid group ids') do
      params = { group_ids: ([Faker::Number.number(digits: 8).to_i]) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('group_ids').to(eq(response_body['errors'][0]['field']))
      expect('invalid group_id').to(eq(response_body['errors'][0]['message']))
    end
    it('create with invalid user ids') do
      params = { user_ids: ([Faker::Number.number(digits: 8).to_i]) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('user_ids').to(eq(response_body['errors'][0]['field']))
      expect('invalid user_id').to(eq(response_body['errors'][0]['message']))
    end
    it('create with more than five groups') do
      params = { group_ids: (Array.new((Ticket::ApiTicketConstants::MAX_RESPONDER_GROUPS_LENGTH + 1)) do
        Faker::Number.number(digits: 8).to_i
      end) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(400)
      response_body = parse_response(@response.body)
      expect('invalid_value').to(eq(response_body['errors'][0]['code']))
      expect('group_ids').to(eq(response_body['errors'][0]['field']))
      expect('Has 6 characters, it should have minimum of 0 characters and can have maximum of 5 characters').to(eq(response_body['errors'][0]['message']))
    end
    it('create with more than five users') do
      params = { user_ids: (Array.new((Ticket::ApiTicketConstants::MAX_RESPONDER_GROUPS_LENGTH + 1)) do
        Faker::Number.number(digits: 8).to_i
      end) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(400)
      response_body = parse_response(@response.body)
      expect('invalid_value').to(eq(response_body['errors'][0]['code']))
      expect('user_ids').to(eq(response_body['errors'][0]['field']))
      expect('Has 6 characters, it should have minimum of 0 characters and can have maximum of 5 characters').to(eq(response_body['errors'][0]['message']))
    end
    it('create with duplicate group') do
      create_responders(@ocs_group)
      params = { group_ids: ([@ocs_group.id]) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('responder already linked').to(eq(response_body['errors'][0]['message']))
    end

    it('create with duplicate users') do
      create_responders(@agent, object_type: :user)
      params = { user_ids: ([@agent.id]) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('responder already linked').to(eq(response_body['errors'][0]['message']))
    end

    it('create with duplicate group') do
      create_responders(@ocs_group)
      params = { group_ids: ([@ocs_group.id]) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('responder already linked').to(eq(response_body['errors'][0]['message']))
    end
    it('create with assigned oncall group') do
      @ticket.group_id = @ocs_group.id
      @ticket.save
      params = { group_ids: ([@ocs_group.id]) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('group_ids').to(eq(response_body['errors'][0]['field']))
      expect('responder assigned already').to(eq(response_body['errors'][0]['message']))
    end
    it('create with invalid group data type') do
      params = { group_ids: (['1']) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(400)
      response_body = parse_response(@response.body)
      expect('datatype_mismatch').to(eq(response_body['errors'][0]['code']))
      expect('group_ids').to(eq(response_body['errors'][0]['field']))
      expect('It should be of type Positive Integer').to(eq(response_body['errors'][0]['message']))
    end
    it('create with invalid user data type') do
      params = { user_ids: (['1']) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(400)
      response_body = parse_response(@response.body)
      expect('datatype_mismatch').to(eq(response_body['errors'][0]['code']))
      expect('user_ids').to(eq(response_body['errors'][0]['field']))
      expect('It should be of type Positive Integer').to(eq(response_body['errors'][0]['message']))
    end
    it('create with closed ticket') do
      params = { group_ids: ([@ocs_group.id]) }
      @ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
      @ticket.save
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('ticket_id').to(eq(response_body['errors'][0]['field']))
      expect('invalid ticket state').to(eq(response_body['errors'][0]['message']))
    end
    it('create with resolved ticket') do
      params = { group_ids: ([@ocs_group.id]) }
      @ticket.status = ::Ticket::TicketField::TicketStatus::RESOLVED
      @ticket.save
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('ticket_id').to(eq(response_body['errors'][0]['field']))
      expect('invalid ticket state').to(eq(response_body['errors'][0]['message']))
    end
    it('create with deleted ticket') do
      params = { group_ids: ([@ocs_group.id]) }
      @ticket.deleted = 1
      @ticket.save
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('ticket_id').to(eq(response_body['errors'][0]['field']))
      expect('invalid ticket state').to(eq(response_body['errors'][0]['message']))
    end
    it('create with spam ticket') do
      params = { group_ids: ([@ocs_group.id]) }
      @ticket.spam = 1
      @ticket.save
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('ticket_id').to(eq(response_body['errors'][0]['field']))
      expect('invalid ticket state').to(eq(response_body['errors'][0]['message']))
    end
    it('create with service request ticket') do
      params = { group_ids: ([@ocs_group.id]) }
      @ticket.ticket_type = 'Service Request'
      @ticket.save
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('ticket_id').to(eq(response_body['errors'][0]['field']))
      expect('invalid ticket state').to(eq(response_body['errors'][0]['message']))
    end
    it('create with non ocs group') do
      params = { group_ids: ([@account.groups.first.id]) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('group_ids').to(eq(response_body['errors'][0]['field']))
      expect('invalid group_id').to(eq(response_body['errors'][0]['message']))
    end
    it('create with non agent user') do
      user = @account.users.find_by(helpdesk_agent: false)
      params = { user_ids: ([user.id]) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('user_ids').to(eq(response_body['errors'][0]['field']))
      expect('invalid user_id').to(eq(response_body['errors'][0]['message']))
    end
    it('create with five groups') do
      Ticket::ApiTicketConstants::MAX_RESPONDER_GROUPS_LENGTH.times do |i|
        ocs_group = create_group_with_agents(@account, ocs_schedule_id: (1 + i), agent_ids: ([@agent.id]))
        create_responders(ocs_group)
      end
      create_responders(@ocs_group)
      params = { group_ids: ([@ocs_group.id]) }
      post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
      assert_response(422)
      response_body = parse_response(@response.body)
      expect('limit').to(eq(response_body['errors'][0]['field']))
      expect('responder limit exceeded').to(eq(response_body['errors'][0]['message']))
    end
    it('create') do
      Sidekiq::Testing.disable! do
        params = { group_ids: ([@ocs_group.id]) }
        fresh_pipe_queue = Sidekiq::Queue.new('to_fresh_pipe_trial')
        ocs_notification_queue = Sidekiq::Queue.new('lightweight_high')
        fresh_pipe_queue.clear
        ocs_notification_queue.clear
        post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: @ticket.display_id), false))
        assert_response(200)
        response_body = parse_response(@response.body)
        expect(true).to(eq(response_body['success']))
        fresh_pipe_queue.each do |job|
          params = job.args.first['params']
          ticket_responders = params['central_changes']['model_changes']['ticket_responders']['added'].first
          expect(@ocs_group.id).to(eq(ticket_responders['id']))
          expect(@ocs_group.name).to(eq(ticket_responders['name']))
        end
        ocs_notification_queue.each do |job|
          args = job.args.first
          ticket_responders = args['changes']['ticket_responders']['added'].first
          expect(@ticket.id).to(eq(args['incident_id']))
          expect('update').to(eq(args['transaction_type']))
          expect(@ocs_group.id).to(eq(ticket_responders['id']))
          expect(@ocs_group.name).to(eq(ticket_responders['name']))
        end
      end
    end

    context 'when agent without access to secondary workspace tries to add oncall responder group to ticket in secondary workspace' do
      it 'should return 403 and not allow the agent to add the oncall responder group' do
        secondary_workspace = create_workspace({ name: 'Test Workspace 1' })
        Workspace.primary_workspace.make_current
        secondary_workspace_group = create_group_with_agents(@account, ocs_schedule_id: 1, agent_ids: ([@agent.id]), workspace_id: secondary_workspace.display_id)
        secondary_workspace_ticket = create_ticket({ workspace_id: secondary_workspace.display_id })
        allow_any_instance_of(Ticket::OncallResponderDelegator).to receive(:invalid_ticket_state?).and_return(false)
        allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@agent))
        allow(@controller).to receive(:validatable_workspace_id).and_call_original
        allow(@agent).to receive(:privilege?).with(:notify_oncall_responders, secondary_workspace_ticket, options: ({ workspace_id: secondary_workspace.display_id, account_level_access: false })).and_call_original
        params = { group_ids: ([secondary_workspace_group.id]) }

        post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: secondary_workspace_ticket.display_id), false))

        expect(@controller).to have_received(:validatable_workspace_id)
        expect(@agent).to have_received(:privilege?).with(:notify_oncall_responders, secondary_workspace_ticket, options: ({ workspace_id: secondary_workspace.display_id, account_level_access: false }))
        assert_response(403)
      end
      it('Should not allow to add if the user doesnt not have access to the ticket in the same workspace via group') do
        Workspace.primary_workspace.make_current
        privileged_group = create_group(@account, { name: 'privileged_group' })
        unprivileged_group = create_group(@account, { name: 'unprivileged_group' })
        role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 notify_oncall_responders)})
        roles = [{role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: privileged_group.id}]
        edit_in_specified_group_agent = add_agent(@account, { member_of: [privileged_group.id, unprivileged_group.id], user_roles_attributes: roles })
        ticket = create_ticket({ workspace_id: Workspace.primary_workspace.display_id, status: 2 }, unprivileged_group)
        params = { group_ids: ([@ocs_group.id]) }
        log_in(edit_in_specified_group_agent)
        allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(edit_in_specified_group_agent))
        post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: ticket.display_id), false))
        assert_response(403)
        response_body = JSON.parse(response.body).symbolize_keys
        expect(response_body).to eq({code: 'access_denied', message: 'You are not authorized to perform this action.'})
      end
      it('Should  allow to add if the user have access to the ticket in the same workspace via group') do
        Workspace.primary_workspace.make_current
        privileged_group = create_group(@account, { name: 'privileged_group' })
        role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 notify_oncall_responders)})
        roles = [{role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: privileged_group.id}]
        edit_in_specified_group_agent = add_agent(@account, { member_of: [privileged_group.id], user_roles_attributes: roles })
        ticket = create_ticket({ workspace_id: Workspace.primary_workspace.display_id, status: 2 }, privileged_group)
        params = { group_ids: ([@ocs_group.id]) }
        log_in(edit_in_specified_group_agent)
        allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(edit_in_specified_group_agent))
        post(:create, controller_params(wrap_cname(params).merge!(version: 'private', ticket_id: ticket.display_id), false))
        assert_response(200)
      end
    end

    def invalid_ticket_display_id
      Faker::Number.number(digits: 8).to_i
    end
    def wrap_cname(params = {})
      { oncall_responder: params }
    end
    def create_responders(group, object_type: :group)
      @ticket.ticket_responders.create(object_id: group.id, account_id: @agent.account_id, object_type: object_type)
    end
  end
end
