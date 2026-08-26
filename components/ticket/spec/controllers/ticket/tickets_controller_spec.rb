# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../../../offboarding/spec/offboarding_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/product_helper.rb')

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include TicketHelper
  include TestCaseMethods
  include ConversationsTestHelper
  include ControllerTestHelper
  include EmployeeOnboardingHelper
  include OffboardingHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketFieldsTestHelper
  include Ticket::TicketFieldsSpecHelper
  include Ticket::TicketsPrivateApiHelper
  include GroupHelper
  include WorkspaceHelper
  include ClientHelper
  include UsersHelper
  include RolesHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Cmdb::CmdbTestHelper
  include Ticket::RequestedItemsTestHelper
  include Cmdb::ProductHelper
  include SurveysHelper
  include WorkspacesHelper
  include AutomationsHelper
  include WorkloadHelper
  include AccountHelper
  # include Ticket::WorkspaceHelper
  include Ticket::ChangeAssociationHelper
  include Redis::RedisKeys
  include Ticket::ArchivalHelper
  include Itil::ModulesAssociationHelper
  include Itil::ItilModuleHelper
  include ConfigHelper
  include Itil::ApprovalsMicroserviceHelper
  include AttachmentHelper

  before { setup }

  def wrap_cname(params)
    { ticket: params }
  end

  describe '#Ticket list enhancements' do
    describe '#Spam and unspam' do
      before(:each) do
        stub_private_api
      end

      it 'should not spam tickets if ticket count is more than 100' do
        post :spam_multiple, construct_params({ids: [*1..110], version: 'private'})
        assert_response 400
      end

      it 'should not unspam tickets if ticket count is more than 100' do
        post :unspam_multiple, construct_params({ids: [*1..110], version: 'private'})
        assert_response 400
      end

      it 'should not spam tickets for invalid params' do
        put :spam_multiple, construct_params({ids: ['1']})
        result = JSON.parse(response.body)
        expect(result['errors'][0]['message']).to eql('It should be of type Positive Integer')
      end

      it 'should not spam mulitple for unauthorized agent' do
        multi_tickets = tickets(50)
        ticket_display_ids = []
        multi_tickets.each do |tic|
          tic.update(spam: false)
          ticket_display_ids << tic.display_id
        end
        role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
        role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
        restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
        Sidekiq::Testing.inline! do
          post :spam_multiple, construct_params({ids: ticket_display_ids, version: 'private'})
        end
        assert_response 207
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == ticket_display_ids
        assert result['errors'][0]['code'] == 'access_denied'
      end

      it 'should not unspam mulitple for invalid params' do
        put :unspam_multiple, construct_params({ids: ['1']})
        result = JSON.parse(response.body)
        expect(result['errors'][0]['message']).to eql('It should be of type Positive Integer')
      end

      it 'should unspam mulitple tickets' do
        multi_tickets = tickets(50)
        ticket_display_ids = []
        multi_tickets.each do |ticket|
          ticket.update(spam: true)
          ticket_display_ids << ticket.display_id
        end
        Sidekiq::Testing.inline! do
          post :unspam_multiple, construct_params({ids: ticket_display_ids, version: 'private'})
        end
        assert_response 204
      end

    end

    describe '#Assign multiple' do

      before(:each) do
        stub_private_api
      end

      it 'should not bulk assign if ticket count is more than 100' do
        put :assign_multiple, construct_params({ids: [*1..110], responder_id: @agent.id})
        assert_response 400
      end

      it 'should not bulk assign agent without params' do
        put :assign_multiple, construct_params({})
        response_data = JSON.parse(response.body)
        expect(response_data['errors']).to match_json_expression([
          bad_request_error_pattern('ids', :missing_field),
          bad_request_error_pattern('responder_id', :missing_field)
        ])
      end

      it 'should not bulk assign agent for invalid ticket params' do
        put :assign_multiple, construct_params({ids: ['11'], responder_id: @agent.id})
        response_data = JSON.parse(response.body)
        expect(response_data['description']).to eql('Validation failed')
        expect(response_data['errors'][0]['message']).to eql('It should be of type Positive Integer')
      end

      it 'should not bulk assign agent for invalid agent params' do
        put :assign_multiple, construct_params({ids: [1], responder_id: 0})
        response_data = JSON.parse(response.body)
        expect(response_data['errors']).to match_json_expression([
          bad_request_error_pattern('responder_id', nil, append_msg: 'It should be of type Positive Integer', code: :invalid_value)
        ])
      end

      it 'should not bulk assign agent for invalid group params' do
        put :assign_multiple, construct_params({ids: [1], responder_id: @agent.id, group_id: -1})
        response_data = JSON.parse(response.body)
        expect(response_data['errors']).to match_json_expression([
          bad_request_error_pattern('group_id', nil, append_msg: 'It should be of type Positive Integer', code: :invalid_value)
        ])
      end

      it 'should not bulk assign agent for invalid agent group' do
        invalid_agent_id = Time.now.to_i
        invalid_group_id = Time.now.to_i
        put :assign_multiple, construct_params({ids: [1], responder_id: invalid_agent_id, group_id: invalid_group_id})
        response_data = JSON.parse(response.body)
        expect(response_data['errors']).to match_json_expression([
          bad_request_error_pattern('agent_id', nil, append_msg: I18n.t('itil.change.tasks.invalid_agent'), code: :invalid_value),
          bad_request_error_pattern('group_id', nil, append_msg: I18n.t('cmdb.contract.invalid_group_id'), code: :invalid_value),
          bad_request_error_pattern('agent_group', nil, append_msg: I18n.t('cmdb.import.errors.agent_group_mismatch'), code: :invalid_value)
        ])
      end

      it 'should not bulk assign agent when agent not belongs to group' do
        bulk_assign_group = create_group(@account, { name: 'bulk_assign' })
        put :assign_multiple, construct_params({ids: [1], responder_id: @agent.id, group_id: bulk_assign_group.id})
        response_data = JSON.parse(response.body)
        expect(response_data['errors']).to match_json_expression([
          bad_request_error_pattern('agent_group', nil, append_msg: I18n.t('cmdb.import.errors.agent_group_mismatch'), code: :invalid_value)
        ])
      end

      it 'should bulk assign agent with agent not belongs to ticket assigned group' do
        group = create_group(@account, { name: 'assign' })
        ticket = create_ticket({ status: 2 }, group)
        put :assign_multiple, construct_params({ids: [ticket.display_id], responder_id: @agent.id})
        assert_response 207
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == [ticket.display_id]
        assert result['errors'][0]['code'] == 'violated_agent_groups_items'
        group.delete
      end

      # Privilege case for bulk assign
      it 'should throw access denied for bulk assign agent' do
        ticket = create_ticket(ticket_params_hash)
        requester = add_new_user(@account)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(requester.single_access_token, 'X')
        put :assign_multiple, construct_params({ids: [ticket.display_id], responder_id: requester.id})
        expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
      end

      it 'should throw access denied for agent with restricted access' do
        ticket = fetch_ticket
        role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
        role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
        restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
        put :assign_multiple, construct_params({ids: [ticket.display_id], responder_id: restricted_agent.id})
        assert_response 207
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == [ticket.display_id]
        assert result['errors'][0]['code'] == 'access_denied'
      end

      it 'should throw access denied for agent with group access' do
        ticket = fetch_ticket
        role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
        role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
        restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
        put :assign_multiple, construct_params({ids: [ticket.display_id], responder_id: restricted_agent.id})
        assert_response 207
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == [ticket.display_id]
        assert result['errors'][0]['code'] == 'access_denied'
      end

      it 'should perform bulk assign for agent belongs to ticket assigned group' do
        group = create_group_with_agents(@account, agent_list: [@agent.id])
        multi_tickets = tickets(50)
        ticket_display_ids = []
        ticket_workspace_ids = []
        multi_tickets.each do |tic|
          tic.update(group_id: group.id)
          ticket_display_ids << tic.display_id
          ticket_workspace_ids << tic.workspace_id
        end
        ticket_workspace_ids.uniq.each do |workspace|
          wrkspace = @account.workspaces.create({display_id: workspace, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
          @agent.workspace_privileges.create(workspace_id: wrkspace.display_id)
        end
        Sidekiq::Testing.inline! do
          put :assign_multiple, construct_params({ids: ticket_display_ids, responder_id: @agent.id})
        end
        assert_response 204
        multi_tickets.each do |ticket|
          assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).responder_id == @agent.id
        end
      ensure
        group.delete
      end

      it 'should perform bulk assign with agent and group' do
        group = create_group_with_agents(@account, agent_list: [@agent.id])
        multi_tickets = tickets(50)
        ticket_display_ids = multi_tickets.map(&:display_id)
        ticket_workspace_ids = multi_tickets.map(&:workspace_id)
        ticket_workspace_ids.uniq.each do |workspace|
          wrkspace = @account.workspaces.create({display_id: workspace, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
          @agent.workspace_privileges.create(workspace_id: wrkspace.display_id)
        end
        Sidekiq::Testing.inline! do
          put :assign_multiple, construct_params({ids: ticket_display_ids, responder_id: @agent.id, group_id: group.id})
        end
        assert_response 204
      end

      it 'should throw validation if business rule fails' do
        test_ticket = create_ticket
        create_business_rule
        put :assign_multiple, construct_params({ids: [test_ticket.display_id], responder_id: @agent.id})
        assert_response 207
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == [test_ticket.display_id]
        assert result['errors'][0]['code'] == 'violated_business_rules'
      ensure
        destroy_business_rule
      end

      it 'should bulk assign agent when agent and group is mandatory' do
        make_ticket_field('default_group', true)
        make_ticket_field('default_agent', true)
        test_ticket = create_ticket(responder_id: @agent.id)
        workspace = @account.workspaces.create({display_id: test_ticket.workspace_id, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
        @agent.workspace_privileges.create(workspace_id: workspace.display_id)
        Sidekiq::Testing.inline! do
          put :assign_multiple, construct_params({ids: [test_ticket.display_id], responder_id: @agent.id})
        end
        assert_response 204
        test_ticket.reload
        assert_equal test_ticket.responder_id, @agent.id
      ensure
        make_ticket_field('default_group', false)
        make_ticket_field('default_agent', false)
      end

      context 'when account mode is MSP', account_mode: :msp do
        let(:client1) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
        let(:client2) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
        let(:ticket) { create_ticket(responder_id: nil, workspace_id: client1.display_id) }
        let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
        let(:user_role_attributes1) do
          [
            { role_id: agent_data_role1.id, workspace_id: client1.display_id }
          ]
        end
        let(:user_role_attributes2) do
          [
            { role_id: agent_data_role1.id, workspace_id: client2.display_id }
          ]
        end
        let(:agent1) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes1 }) }
        let(:agent2) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes2 }) }

        before(:each) do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        end

        it 'should bulk assign agent when agent has access to the workspace' do
          display_ids = [ticket.display_id]
          params = { ids: display_ids, responder_id: agent1.id }
          Sidekiq::Testing.inline! do
            put(:assign_multiple, construct_params(params))
          end
          expect(response).to have_http_status(:no_content)
          expect(ticket.reload.responder_id).to eq(agent1.id)
        end

        it 'should not bulk assign agent when agent does not have access to the workspace' do
          display_ids = [ticket.display_id]
          params = { ids: display_ids, responder_id: agent2.id }
          Sidekiq::Testing.inline! do
            put(:assign_multiple, construct_params(params))
          end
          expect(response).to have_http_status(:multi_status)
          expect(ticket.reload.responder_id).to eq(nil) # does not assign it to agent2
        end
      end

      context 'when account mode is ITSM' do
        let(:workspace1) { Workspace.primary_workspace }
        let(:workspace2) { create_workspace({ primary: false }) }
        let(:ticket) { create_ticket(workspace_id: workspace1.display_id) }
        let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
        let(:user_role_attributes1) do
          [
            { role_id: agent_data_role1.id, workspace_id: workspace1.display_id }
          ]
        end
        let(:user_role_attributes2) do
          [
            { role_id: agent_data_role1.id, workspace_id: workspace2.display_id }
          ]
        end
        let(:agent1) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes1 }) }
        let(:agent2) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes2 }) }

        before(:each) do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        end

        it 'should bulk assign agent when agent has access to the workspace' do
          display_ids = [ticket.display_id]
          params = { ids: display_ids, responder_id: agent1.id }
          Sidekiq::Testing.inline! do
            put(:assign_multiple, construct_params(params))
          end
          expect(response).to have_http_status(:no_content)
          expect(ticket.reload.responder_id).to eq(agent1.id)
        end

        it 'should not bulk assign agent when agent does not have access to the workspace' do
          display_ids = [ticket.display_id]
          params = { ids: display_ids, responder_id: agent2.id }
          Sidekiq::Testing.inline! do
            put(:assign_multiple, construct_params(params))
          end
          expect(response).to have_http_status(:multi_status)
          expect(ticket.reload.responder_id).to eq(nil) # does not assign it to agent2
        end
      end
    end

    describe '#Pickup' do

      before(:each) do
        stub_private_api
      end

      it 'should not bulk assign if ticket count is more than 100' do
        put :pick_up, construct_params({ids: [*1..110]})
        assert_response 400
      end

      it 'should assign only valid tickets' do
        put :pick_up, construct_params({ids: [Time.now.to_i]})
        assert_response 207
      end

      it 'should not assign tickets when business rule is violated' do
        test_ticket = create_ticket
        create_business_rule
        put :pick_up, construct_params({ids: [test_ticket.display_id]})
        assert_response 207
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == [test_ticket.display_id]
        assert result['errors'][0]['code'] == 'violated_business_rules'
      ensure
        destroy_business_rule
        test_ticket&.destroy
      end

    end

    describe '#Empty trash' do

      before(:each) do
        stub_private_api
      end

      it 'should delete the tickets in the trash' do
        multi_tickets = tickets(50)
        multi_tickets.each do |tic|
          tic.update(deleted: true)
        end
        del_tic = create_ticket
        Sidekiq::Testing.inline! do
          delete :empty_trash, format: :json
        end
        expect(response).to have_http_status(204)
        multi_tickets.each do |ticket|
          assert Helpdesk::Ticket.find_by(display_id: ticket.display_id) == nil
        end
        expect(@account.tickets.find_by(id: del_tic.id)).to be_eql(del_tic)
      end

      it 'should delete the tickets in the trash when agent has group ticket permission' do
        params = ticket_params_hash.merge(deleted: true)
        agent = Agent.find_by(user_id: @agent.id)
        agent.update(scopes: 2)
        del_tic1 = create_ticket(params)
        del_tic2 = create_ticket(params)
        del_tic3 = create_ticket(params)
        Sidekiq::Testing.inline! do
          delete :empty_trash, format: :json
        end
        expect(response).to have_http_status(204)
        expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
      end

      it 'should delete the tickets in the trash when agent has assigned ticket permission' do
        params = ticket_params_hash.merge(deleted: true)
        agent = Agent.find_by(user_id: @agent.id)
        agent.update(scopes: 4)
        del_tic1 = create_ticket(params)
        del_tic2 = create_ticket(params)
        del_tic3 = create_ticket(params)
        Sidekiq::Testing.inline! do
          delete :empty_trash, format: :json
        end
        expect(response).to have_http_status(204)
        expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
      end

      it 'should partially delete the tickets in the trash when user does not have delete ticket permission' do
        params = ticket_params_hash
        @create_group ||= create_group_with_agents(@account, agent_list: [agent.id])
        agent = Agent.find_by(user_id: @agent.id)
        agent.update(scopes: 2)
        del_tic1 = create_ticket(params)
        del_tic1.update(group_id: @create_group.id)
        del_tic2 = create_ticket(params)
        del_tic2.update(group_id: @create_group.id)
        user = User.where("id != #{agent.id} ").first || add_new_user(@account)
        del_tic3 = create_ticket(params)
        del_tic3.update(responder_id: user.id)
        delete :destroy, construct_params({id: del_tic1.display_id, version: 'private'})
        delete :destroy, construct_params({id: del_tic2.display_id, version: 'private'})
        delete :destroy, construct_params({id: del_tic3.display_id, version: 'private'})
        Sidekiq::Testing.inline! do
          delete :empty_trash, format: :json
        end
        expect(response).to have_http_status(204)
        expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
      end
    end

    describe '#Delete Forever' do

      before(:each) do
        stub_private_api
      end

      it 'should not delete the tickets forever if count is more than 100' do
        Sidekiq::Testing.inline! do
          delete :delete_forever, controller_params(ids: [*1..110].join(','))
        end
        assert_response 400
      end

      it 'should delete the archived tickets forever' do
        test_tkt = create_ticket({status: 5})
        tkt_id = test_tkt.id
        stub_archived_lego_record(tkt_id)
        arch_tkt = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
        Sidekiq::Testing.inline! do
          delete 'delete_forever', params: {'ids': "#{arch_tkt.display_id}", 'archived': true }, format: :json
        end
        expect { arch_tkt.reload }.to raise_error(ActiveRecord::RecordNotFound)
      end

      it 'should delete tickets forever when agent have group tickets permission' do
        params = ticket_params_hash.merge(deleted: true)
        agent = Agent.find_by(user_id: @agent.id)
        agent.update(scopes: 2)
        del_tic1 = create_ticket(params)
        del_tic2 = create_ticket(params)
        del_tic3 = create_ticket(params)
        Sidekiq::Testing.inline! do
          delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
        end
        expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
      end

      it 'should delete tickets forever when agent have assiged tickets scope permission' do
        params = ticket_params_hash.merge(deleted: true)
        agent = Agent.find_by(user_id: @agent.id)
        agent.update(scopes: 4)
        del_tic1 = create_ticket(params)
        del_tic2 = create_ticket(params)
        del_tic3 = create_ticket(params)
        Sidekiq::Testing.inline! do
          delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
        end
        expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic2.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic3.id)).to be_nil
      end

      it 'should delete only soft deleted tickets during delete forever' do
        del_tic1 = create_ticket(deleted: true)
        del_tic2 = create_ticket
        del_tic3 = create_ticket
        Sidekiq::Testing.inline! do
          delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
        end
        expect(response).to have_http_status(207)
        response_hash = parse_response(response.body)
        expect(response_hash['success']).to eql('partial')
        expect(response_hash['total_count']).to be(3)
        expect(response_hash['success_count']).to be(1)
        expect(response_hash['failed_count']).to be(2)
        expect(response_hash['failed_count']).to be(2)
        expect(response_hash['errors'][0]['ids']).to eql([del_tic2.display_id, del_tic3.display_id])
        expect(response_hash['errors'][0]['code']).to eql('access_denied')
        expect(@account.tickets.find_by(id: del_tic1.id)).to be_nil
        expect(@account.tickets.find_by(id: del_tic2.id)).to be_eql(del_tic2)
        expect(@account.tickets.find_by(id: del_tic3.id)).to be_eql(del_tic3)
      end

      it 'should enqueue ticket delete forever job' do
        Sidekiq::Worker.clear_all
        del_tic1 = create_ticket(deleted: true)
        del_tic2 = create_ticket(deleted: true)
        del_tic3 = create_ticket(deleted: true)
        Sidekiq::Testing.inline! do
          delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
        end
        expect(response).to have_http_status(204)
      end

      it 'should enqueue delete forever job when agent have group tickets permission' do
        params = ticket_params_hash.merge(deleted: true)
        agent = Agent.find_by(user_id: @agent.id)
        agent.update(scopes: 2)
        Sidekiq::Worker.clear_all
        del_tic1 = create_ticket(params)
        del_tic2 = create_ticket(params)
        del_tic3 = create_ticket(params)
        Sidekiq::Testing.inline! do
          delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
        end
        expect(response).to have_http_status(204)
      end

      it 'should enqueue delete forever job when agent have assiged tickets scope permission' do
        params = ticket_params_hash.merge(deleted: true)
        agent = Agent.find_by(user_id: @agent.id)
        agent.update(scopes: 4)
        Sidekiq::Worker.clear_all
        del_tic1 = create_ticket(params)
        del_tic2 = create_ticket(params)
        del_tic3 = create_ticket(params)
        Sidekiq::Testing.inline! do
          delete :delete_forever, controller_params(ids: "#{del_tic1.display_id}, #{del_tic2.display_id}, #{del_tic3.display_id}")
        end
        expect(response).to have_http_status(204)
      end
    end

    describe '#Execute scenario' do

      before(:each) do
        stub_private_api
      end

      it 'should not execute scenario if ticket count is more than 100' do
        params = { ids: [*1..110], scenario_id: 1212  }
        put :execute_scenario, construct_params(params, params)
        assert_response 400
      end

      it 'should not execute scenario when id is wrong' do
        ticket1 = create_ticket
        params = { ids: [ticket1.display_id], scenario_id: 1212  }
        put :execute_scenario, construct_params(params, params)
        assert_response 400
        response_data = JSON.parse(response.body)
        expect(response_data['description']).to eql('Validation failed')
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('invalid_scenario_id', :invalid_id, id: 1212)])
      end

      it 'should not execute scenario when ticket ids is wrong' do
        scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id} ))
        params = { ids: [12112121], scenario_id: scn_automation.id }
        put :execute_scenario, construct_params(params, params)
        assert_response 400
        response_data = JSON.parse(response.body)
        expect(response_data['description']).to eql('Validation failed')
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('invalid_ticket_ids', :invalid_list, { list: '12112121' })])
      end

      it 'should not execute scenario when scenario id is not present' do
        ticket1 = create_ticket
        params = { ids: [ticket1.display_id]  }
        put :execute_scenario, construct_params(params, params)
        assert_response 400
        response_data = JSON.parse(response.body)
        expect(response_data['description']).to eql('Validation failed')
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('scenario_id', 'It should be of type Positive Integer', { code: 'missing_field' })])
      end

      it 'should not execute scenario when scenario id is not positive integer' do
        ticket1 = create_ticket
        params = { ids: [ticket1.display_id], scenario_id: -100  }
        put :execute_scenario, construct_params(params, params)
        assert_response 400
        response_data = JSON.parse(response.body)
        expect(response_data['description']).to eql('Validation failed')
        expect(response_data['errors'][0]['message']).to eql('It should be of type Positive Integer')
      end

      it 'should not execute scenario when agent doesnt have access to the scenario' do
        role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 merge_or_split_ticket), modules_scope: {"tickets_scope": '2'}})
        temp_agent = add_agent(@account, active: 1, role_ids: [role.id])
        scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: temp_agent.id} ))
        ticket1 = create_ticket
        params = { ids: [ticket1.display_id], scenario_id: scn_automation.id }
        put :execute_scenario, construct_params(params, params)
        assert_response 403
        response_data = JSON.parse(response.body)
        expect(response_data['description']).to eql('Validation failed')
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('access_denied', :access_denied, { code: 'access_denied' })])
      end

      it 'should execute scenario on given ticket ids' do
        multi_tickets = tickets(50)
        ticket_display_ids = multi_tickets.map(&:display_id)
        scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id} ))
        params = { ids: ticket_display_ids, scenario_id: scn_automation.id }
        Sidekiq::Testing.inline! do
          put :execute_scenario, construct_params(params, params)
        end
        response_hash = parse_response(response.body)
        assert_response 202
        assert_equal ticket_display_ids, response_hash['ids']
        multi_tickets.each do |ticket|
          assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).priority == TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        end
      end

      it 'should execute scenario on single ticket' do
        ticket1 = create_ticket
        scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id} ))
        params = { ids: [ticket1.display_id], scenario_id: scn_automation.id }
        put :execute_scenario, construct_params(params, params)
        assert_response 204
        assert_equal TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high], ticket1.reload.priority
      end

      it 'should not execute scenario on single ticket due to item save failure' do
        ticket = create_ticket
        scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id, action_data: [{name: 'priority', value: '100'}]} ))
        params = { ids: [ticket.display_id], scenario_id: scn_automation.id }
        put :execute_scenario, construct_params(params, params)
        assert_response 400
        response_data = JSON.parse(response.body)
        expect(response_data['description']).to eql('Validation failed')
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('priority', 'should be a valid priority')])
      end

      it 'should not execute scenario on single ticket due to business rule on priority' do
        ticket1 = create_ticket
        create_business_rule( rule_data: {"action_data": {"action": [{"name": ['priority'], "property": 'disable'}]}, "condition_data": {"all": [{"name": 'status', "value": '2', "operator": 'is', "evaluate_on": 'current_entity'}]}})
        scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id} ))
        params = { ids: [ticket1.display_id], scenario_id: scn_automation.id }
        allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(true)
        put :execute_scenario, construct_params(params, params)
        response_hash = parse_response(response.body)
        assert_response 400
        response_hash = response_hash['errors'][0]
        assert_equal 'Business Rules Violated', response_hash['message']
        assert_equal 'priority', response_hash['description']['field_is_disabled']
        assert_equal 'violated_business_rules', response_hash['code']
      ensure
        destroy_business_rule
      end

      it 'should not execute scenario on single ticket due to business rule on status' do
        ticket1 = create_ticket
        create_business_rule( rule_data: {"action_data": {"action": [{"name": ['status'], "property": 'disable'}]}, "condition_data": {"all": [{"name": 'status', "value": '2', "operator": 'is', "evaluate_on": 'current_entity'}]}})
        scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id, action_data: [{name: 'status', value: '3'}]} ))
        params = { ids: [ticket1.display_id], scenario_id: scn_automation.id }
        allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(true)
        put :execute_scenario, construct_params(params, params)
        response_hash = parse_response(response.body)
        assert_response 400
        response_hash = response_hash['errors'][0]
        assert_equal 'Business Rules Violated', response_hash['message']
        assert_equal 'status', response_hash['description']['field_is_disabled']
        assert_equal 'violated_business_rules', response_hash['code']
      ensure
        destroy_business_rule
      end

      it 'should not execute scenario on single ticket due to Parent BR restricting add_task' do
        Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
        Account.current.enable_itsm_task_business_rule!
        ticket1 = create_ticket
        create_business_rule(
          rule_data: {
            action_data: {
              action: [{ name: [BusinessRules::Constants::ADD_TASK], property: 'disable' }]
            },
            condition_data: { all: nil }
          },
          module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
          form_type: BusinessRules::Constants::FORM_TYPE[:both],
          user_type: BusinessRules::Constants::USER_TYPE[:agent],
          rule_type: BusinessRules::Constants::RULE_TYPE[:both],
          workspace_id: ticket1.workspace_id,
          state: BusinessRules::Constants::STATE[:active]
        )
        scn_automation = create_scn_automation_rule(get_scenario_automation_params(
          { agent_id: @agent.id, action_data: [{ name: 'add_task', value: '3' }] }
        ))
        params = { ids: [ticket1.display_id], scenario_id: scn_automation.id }
        put :execute_scenario, construct_params(params, params)
        response_hash = parse_response(response.body)
        assert_response 400
        response_hash = response_hash['errors'][0]
        assert_equal 'Business Rules Violated', response_hash['message']
        assert_equal 'violated_business_rules', response_hash['code']
        description = response_hash['description']
        expect(description).to be_present
        expect(description.keys).not_to be_empty
      ensure
        destroy_business_rule
      end

      it 'should not execute scenario on multiple ticket due to business rule on priority' do
        Sidekiq::Worker.clear_all
        create_business_rule( rule_data: {"action_data": {"action": [{"name": ['priority'], "property": 'disable'}]}, "condition_data": {"all": [{"name": 'status', "value": '2', "operator": 'is', "evaluate_on": 'current_entity'}]}})
        ticket1 = create_ticket
        ticket2 = create_ticket
        ticket3 = create_ticket
        ticket_priority = ticket1.priority
        scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id} ))
        params = { ids: [ticket1.display_id, ticket2.display_id, ticket3.display_id], scenario_id: scn_automation.id }
        allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(true)
        Sidekiq::Testing.inline! do
          put :execute_scenario, construct_params(params, params)
        end
        response_hash = parse_response(response.body)
        assert_response 202
        assert_equal [ticket1.display_id, ticket2.display_id, ticket3.display_id], response_hash['ids']
        assert_equal ticket_priority, ticket1.reload.priority
        assert_equal ticket_priority, ticket2.reload.priority
        assert_equal ticket_priority, ticket3.reload.priority
      ensure
        destroy_business_rule
      end

      it 'should not execute scenario on multiple ticket due to business rule on status' do
        Sidekiq::Worker.clear_all
        create_business_rule( rule_data: {"action_data": {"action": [{"name": ['status'], "property": 'disable'}]}, "condition_data": {"all": [{"name": 'status', "value": '2', "operator": 'is', "evaluate_on": 'current_entity'}]}})
        ticket1 = create_ticket
        ticket2 = create_ticket
        ticket3 = create_ticket
        ticket_status = ticket1.status
        scn_automation = create_scn_automation_rule(get_scenario_automation_params( {agent_id: @agent.id, action_data: [{name: 'status', value: '3'}]} ))
        params = { ids: [ticket1.display_id, ticket2.display_id, ticket3.display_id], scenario_id: scn_automation.id }
        allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(true)
        Sidekiq::Testing.inline! do
          put :execute_scenario, construct_params(params, params)
        end
        response_hash = parse_response(response.body)
        assert_response 202
        assert_equal [ticket1.display_id, ticket2.display_id, ticket3.display_id], response_hash['ids']
        assert_equal ticket_status, ticket1.reload.status
        assert_equal ticket_status, ticket2.reload.status
        assert_equal ticket_status, ticket3.reload.status
      ensure
        destroy_business_rule
      end
    end

    describe '#Move Workspace' do

      before(:each) do
        stub_private_api
      end

      before_all do
        @account.features.priority_matrix.destroy
      end

      it 'should not move workspace if ticket count is greater than 100' do
        enable_move_ws_checks

        put :move_workspace, params: construct_params({ ids: [*1..110], workspace_id: Workspace.primary_workspace_display_id })[:params]
        assert_response 400
      ensure
        disable_move_ws_checks
      end

      it 'should move workspace' do
        enable_move_ws_checks

        allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
        multi_tickets = tickets(50)
        ticket_display_ids = []
        multi_tickets.each do |tic|
          tic.update(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          ticket_display_ids << tic.display_id
        end
        allow(User).to receive(:current).and_return(User.new())
        allow(User.current).to receive(:privilege?).with(:move_tickets, anything).and_return(true)
        allow(User.current).to receive(:privilege?).with(:edit_ticket_properties, anything).and_return(true)
        Sidekiq::Testing.inline! do
          put :move_workspace, params: construct_params({ ids: ticket_display_ids, workspace_id: Workspace.primary_workspace_display_id })[:params]
        end
        assert_response 204

        allow(User.current).to receive(:privilege?).with(:move_tickets, anything).and_return(true)
        Sidekiq::Testing.inline! do
          put :move_workspace, params: construct_params({ ids: ticket_display_ids, workspace_id: Workspace.primary_workspace_display_id })[:params]
        end
        assert_response 204
        multi_tickets.each do |tic|
          assert Helpdesk::Ticket.find_by(display_id: tic.display_id).workspace_id == Workspace.primary_workspace_display_id
        end
      ensure
        disable_move_ws_checks
      end

      it 'should not move workspace due to insufficient privileges' do
        enable_move_ws_checks
        tickets_to_test = tickets(3)
        ticket_display_ids = tickets_to_test.map(&:display_id)
        allow(User).to receive(:current).and_return(User.new())
        allow(User.current).to receive(:privilege?).with(:edit_ticket_properties, anything).and_return(false)
        allow(User.current).to receive(:privilege?).with(:move_tickets, anything).and_return(false)
        put :move_workspace, params: construct_params({ ids: ticket_display_ids, workspace_id: Workspace.primary_workspace_display_id })[:params]

        expect(response.status).to eq(207)
        expect(JSON.parse(response.body)['errors']).to be_present
      end

      it 'should not move workspace due to insufficient(move) privileges' do
        enable_move_ws_checks
        tickets_to_test = tickets(3)
        ticket_display_ids = tickets_to_test.map(&:display_id)
        allow(User).to receive(:current).and_return(User.new())
        allow(User.current).to receive(:privilege?).with(:move_tickets, anything).and_return(false)
        put :move_workspace, params: construct_params({ ids: ticket_display_ids, workspace_id: Workspace.primary_workspace_display_id })[:params]

        expect(response.status).to eq(207)
        expect(JSON.parse(response.body)['errors']).to be_present
      end

      it 'should not move workspace if br validation failed' do
        enable_move_ws_checks
        @account.features.business_rules.create unless @account.business_rules_enabled?
        br_create_options = { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, module_type: 1, form_type: 2, flags: 9, rule_data: ({ form_type: 2, user_type: 1, rule_type: 3, action_data: ({ action: ([{ name: (['priority']), property: 'mandate' }]) }), condition_data: ({ all: nil }) }) }
        create_business_rule(br_create_options)
        ticket = create_ticket
        allow(ticket).to receive(:set_bh_policy).and_return(nil)
        ticket.priority = nil
        ticket.save(validate: false)
        allow(User).to receive(:current).and_return(User.new())
        allow(User.current).to receive(:privilege?).with(:move_tickets, anything).and_return(true)
        put :move_workspace, params: construct_params({ ids: [ticket.display_id], workspace_id: Workspace.primary_workspace_display_id })[:params]
        expect(response.status).to eq(204)
      ensure
        disable_move_ws_checks
      end
    end

    describe '#Delete multiple' do

      before(:each) do
        stub_private_api
      end

      it 'should not bulk delete more than 100 tickets' do
        delete :delete_multiple, params: controller_params({ids: [*1..110].join(',')})[:params]
        assert_response 400
        response_data = JSON.parse(response.body)
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ids', I18n.t('helpdesk.flash.enhanced_bulk_action_limit', count: Ticket::ApiTicketConstants::BULK_ACTION_LIMIT))])
      end

      it 'should bulk delete tickets' do
        multi_tickets = tickets(50)
        ticket_display_ids = multi_tickets.map(&:display_id)
        Sidekiq::Testing.inline! do
          delete :delete_multiple, params: controller_params({ids: ticket_display_ids.join(',')})[:params]
        end
        assert_response 204
        multi_tickets.each do |ticket|
          assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).deleted == true
        end
      end

      it 'should bulk delete tickets with partial success' do
        ticket1 = create_ticket
        ticket2 = create_ticket
        ticket3 = Time.now.to_i
        Sidekiq::Testing.inline! do
          delete :delete_multiple, params: controller_params({ids: "#{ticket1.display_id}, #{ticket2.display_id}, #{ticket3}"})[:params]
        end
        assert_response 207
        response_hash = parse_response(response.body)
        assert_equal 'partial', response_hash['success']
        assert_equal 3, response_hash['total_count']
        assert_equal 2, response_hash['success_count']
        assert_equal 1, response_hash['failed_count']
        assert_equal [ticket3], response_hash['errors'][0]['ids']
        assert_equal 'access_denied', response_hash['errors'][0]['code']
        assert_equal true, ticket1.reload.deleted
        assert_equal true, ticket2.reload.deleted
      end
    end

    describe '#Restore multiple' do
      before(:each) do
        stub_private_api
      end

      it 'should not bulk restore more than 100 tickets' do
        put :restore_multiple, construct_params({ids: [*1..110]})
        assert_response 400
        response_data = JSON.parse(response.body)
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ids', I18n.t('helpdesk.flash.enhanced_bulk_action_limit', count: Ticket::ApiTicketConstants::BULK_ACTION_LIMIT))])
      end

      it 'should bulk restore soft deleted tickets' do
        multi_tickets = tickets(50)
        ticket_display_ids = []
        multi_tickets.each do |ticket|
          ticket.update(deleted: true)
          ticket_display_ids << ticket.display_id
        end
        Sidekiq::Testing.inline! do
          put :restore_multiple, params: construct_params({ids: ticket_display_ids})[:params]
        end
        assert_response 204
        multi_tickets.each do |ticket|
          assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).deleted == false
        end
      end

      it 'should bulk restore soft deleted tickets with partial success' do
        ticket1 = create_ticket(deleted: true)
        ticket2 = create_ticket
        ticket3 = create_ticket
        ticket4 = Time.now.to_i
        ticket_ids = [ticket1.display_id, ticket2.display_id, ticket3.display_id, ticket4]
        Sidekiq::Testing.inline! do
          put :restore_multiple, params: construct_params({ids: ticket_ids})[:params]
        end
        assert_response 207
        response_hash = parse_response(response.body)
        assert_equal 'partial', response_hash['success']
        assert_equal 4, response_hash['total_count']
        assert_equal 3, response_hash['success_count']
        assert_equal 1, response_hash['failed_count']
        assert_equal [ticket4], response_hash['errors'][0]['ids']
        assert_equal 'access_denied', response_hash['errors'][0]['code']
        assert_equal false, ticket1.reload.deleted
      end
    end

    describe '#Close multiple' do

      before_all do
        set_private_api
        ticket_field = Helpdesk::TicketField.find_by(required_for_closure: true, field_type: 'custom_text')
        if ticket_field.present?
          ticket_field.update(required_for_closure: false)
          @account.clear_ticket_fields_from_cache
        end
      end

      it 'should not bulk close more than 100 tickets' do
        put :close_multiple, params: construct_params({ids: [*1..110]})[:params]
        assert_response 400
        response_data = JSON.parse(response.body)
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ids', I18n.t('helpdesk.flash.enhanced_bulk_action_limit', count: Ticket::ApiTicketConstants::BULK_ACTION_LIMIT))])
      end

      it 'should bulk close tickets' do
        multi_tickets = tickets(50)
        ticket_display_ids = []
        multi_tickets.each do |ticket|
          ticket_display_ids << ticket.display_id
        end
        Sidekiq::Testing.inline! do
          post :close_multiple, params: construct_params({ids: ticket_display_ids, disable_notification: true, version: 'private'})[:params]
        end
        assert_response 204
      end

      it 'should bulk close tickets successfully when skip_survey_notification is not defined' do
        multi_tickets = tickets(2)
        ticket_display_ids = []
        multi_tickets.each do |ticket|
          ticket_display_ids << ticket.display_id
        end
        allow_any_instance_of(Helpdesk::Ticket).to receive(:respond_to?) do |instance, method_name, include_private = false|
          (method_name == :skip_survey_notification=) ? false : Object.instance_method(:respond_to?).bind_call(instance, method_name, include_private)
        end
        Sidekiq::Testing.inline! do
          post :close_multiple, params: construct_params({ids: ticket_display_ids, disable_notification: true, version: 'private'})[:params]
        end
        assert_response 204
      end

      it 'should skip already closed ticket' do
        ticket1 = create_ticket
        closed_ticket = create_ticket(status: 5)
        ticket_display_ids = [ticket1.display_id, closed_ticket.display_id]
        # passing 2 tickets in request params out of that only one is valid one and other ticket is already closed one.
        # so expecting only one time.
        expect(controller).to receive(:process_item_closure).exactly(1).times.and_call_original
        Sidekiq::Testing.inline! do
          post :close_multiple, params: construct_params({ids: ticket_display_ids, disable_notification: true, version: 'private'})[:params]
        end
        assert_response 204
      end

      it 'should bulk close tickets without notification params' do
        test_ticket1, test_ticket2 = create_ticket, create_ticket
        Sidekiq::Testing.inline! do
          post :close_multiple, params: construct_params({ids: [test_ticket1.display_id, test_ticket2.display_id]})[:params]
        end
        test_ticket1.reload
        test_ticket2.reload
        assert_response 204
      end

      it 'should not bulk close tickets when business rules violated' do
        test_ticket1, test_ticket2 = create_ticket, create_ticket
        create_business_rule
        Sidekiq::Testing.inline! do
          post :close_multiple, params: construct_params({ids: [test_ticket1.display_id, test_ticket2.display_id], disable_notification: true})[:params]
        end
        assert_response 207
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == [test_ticket1.display_id, test_ticket2.display_id]
        assert result['errors'][0]['code'] == 'violated_business_rules'
        expect(test_ticket1.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::CLOSED)
        expect(test_ticket2.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      ensure
        destroy_business_rule
      end

      it 'should not bulk close tickets when closure rules violated' do
        test_ticket1, test_ticket2 = create_ticket, create_ticket
        Config.delete_all
        create_closure_rules
        Sidekiq::Testing.inline! do
          post :close_multiple, params: construct_params({ids: [test_ticket1.display_id, test_ticket2.display_id], disable_notification: true})[:params]
        end
        assert_response 207
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == [test_ticket1.display_id, test_ticket2.display_id]
        assert result['errors'][0]['code'] == 'violated_closure_rules'
        expect(test_ticket1.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::CLOSED)
        expect(test_ticket2.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      ensure
        destroy_closure_rules
      end
    end

    describe '#intelligent_assign_multiple' do
      it 'should return 200 response' do
        ticket1 = create_ticket
        ticket2 = create_ticket
        ticket_ids = [ticket1.display_id, ticket2.display_id]
        put :intelligent_assign_multiple, params: construct_params({ids: ticket_ids})[:params]
        assert_response 204
      end

      it 'should return 207 response' do
        ticket1 = create_ticket
        test_ticket2 = Time.now.to_i
        ticket_ids = [ticket1.display_id, test_ticket2]
        put :intelligent_assign_multiple, params: construct_params({ids: ticket_ids})[:params]
        assert_response 207
      end

      it 'should throw error when more than 100 tickets are passed' do
        put :intelligent_assign_multiple, params: construct_params({ids: [*1..110]})[:params]
        assert_response 400
        response_data = JSON.parse(response.body)
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('ids', I18n.t('helpdesk.flash.enhanced_bulk_action_limit', count: Ticket::ApiTicketConstants::BULK_ACTION_LIMIT))])
      end

      it 'should not call service when no tickets are valid' do
        ticket_ids = [Time.now.to_i]
        key = Itil::RedisKeys::ROUTE_IQ_MIGRATION_IN_PROGRESS % {account_id: @account.id}
        BaseRedis.set_key(key, true)
        put :intelligent_assign_multiple, params: construct_params({ids: ticket_ids})[:params]
        assert_response 400
      ensure
        BaseRedis.remove_key(key)
      end

      it 'should throw error when sync is in progress' do
        ticket_ids = [Time.now.to_i]
        put :intelligent_assign_multiple, params: construct_params({ids: ticket_ids})[:params]
        assert_response 207
      end
    end

    describe '#Associaton Fields' do

      before(:each) do
        stub_private_api
      end

      it 'should return 200 response' do
        get :api_association_fields, controller_params(type: :ticket)
        assert_response 200
      end

      it 'should return 200 response' do
        get :fetch_all_ws_status, controller_params(type: :ticket)
        assert_response 200
      end

      it 'should not send choices for requester department when department search feature is enabled' do
        allow_any_instance_of(Account).to(receive(:department_search_enabled?).and_return(true))
        get :api_association_fields, controller_params(type: :ticket)
        assert_response 200
        assert JSON.parse(response.body)['requester'][2]['choices'].eql?([])
      end

      it 'should not send service item fields when service catalog feature is not present' do
        allow_any_instance_of(Account).to(receive(:features_included?).and_return(false))
        get :api_association_fields, controller_params(type: :ticket)
        assert_response 200
        assert JSON.parse(response.body)['service_item'].eql?(nil)
      end

      it 'should not send asset/impacted services fields when cmdb feature is not present' do
        allow_any_instance_of(Account).to(receive(:features_included?).and_return(false))
        get :api_association_fields, controller_params(type: :ticket)
        assert_response 200
        assert JSON.parse(response.body)['associated_assets'].eql?(nil)
        assert JSON.parse(response.body)['impacted_services'].eql?(nil)
      end

      context 'ITAM Advanced Filter for Tickets' do
        before_all do
          Account.current.enable_itam_powered_from_device42!
          Account.current.features.hardware_asset_management.create
        end

        after(:all) do
          Account.current.clear_itam_powered_from_device42!
          Account.current.features.hardware_asset_management.destroy
        end

        it 'should return 200 response' do
          get :api_association_fields, controller_params(type: :ticket)
          assert_response 200
          json_response = JSON.parse(response.body)
          expect(json_response['associated_inventory'].map { |hash| hash['name'] }).to eq(Ticket::ApiTicketConstants::TICKET_ASSOCIATION_INVENTORY_AND_SERVICES_FIELDS[:associated_inventory].map { |hash| hash[:name] })
          expect(json_response['impacted_itam_services'].map { |hash| hash['name'] }).to eq(Ticket::ApiTicketConstants::TICKET_ASSOCIATION_INVENTORY_AND_SERVICES_FIELDS[:impacted_itam_services].map { |hash| hash[:name] })
        end
      end
    end
  end

  describe 'Archived tickets#' do
    it 'test_private_tabs_for_archived_ticket' do
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
      stub_private_api
      test_tkt = create_ticket({status: 5})
      tkt_id = test_tkt.id
      tkt_display_id = test_tkt.display_id
      stub_archived_lego_record(tkt_id)
      arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt_id)
      expect(arch_ticket).should_not be_nil
      test_tkt = Account.current.tickets.where(id: tkt_id)
      assert_empty(test_tkt)
      get :tabs, construct_params({id: tkt_display_id, version: 'private'})
      assert_response 200
    ensure
      stub_public_api
    end

    it 'should show the archived tickets' do
      stub_private_api
      test_tkt = create_ticket({status: 5})
      stub_archived_lego_record(test_tkt.id)
      arch_tkt = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
      expect(arch_tkt).should_not be_nil
      get :show, controller_params({id: arch_tkt.display_id})
      response = parse_response @response.body
      expect(response['ticket']['subject']).to eql(arch_tkt.subject)
    ensure
      stub_public_api
    end

    it 'should not update archived ticket' do
      stub_private_api
      params_hash = update_ticket_params_hash
      test_tkt = create_ticket({status: 5})
      stub_archived_lego_record(test_tkt.id)
      arch_tkt = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
      expect(arch_tkt).should_not be_nil
      put :update, construct_params({id: test_tkt.display_id}, params_hash)
      expect(response).to have_http_status(403)
      expect(JSON.parse(response.body)['message']).to eql(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])
    ensure
      stub_public_api
    end

    it 'should not destroy archived ticket thourgh public API' do
      stub_public_api
      test_tkt = create_ticket(status: 5, requester_id: @agent.id)
      stub_archived_lego_record(test_tkt.ticket_id)
      delete :destroy, construct_params({id: test_tkt.display_id})
      expect(response).to have_http_status(403)
      expect(JSON.parse(response.body)['message']).to eql(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])
    end

    it 'should not push attachment changes to central when ticket is destroyed' do
      file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
      allow_any_instance_of(Helpdesk::CloudFile).to receive(:destroyed_by_association).and_return(true)
      test_tkt = create_ticket(attachments: { resource: file, description: Faker::Lorem.characters(number: 10) }, cloud_file_attachments: {url: 'test@sample.com', filename: 'test_attachment', application_id: 1})
      delete :destroy, construct_params({id: test_tkt.display_id})
      expect(response).to have_http_status(204)
    end

    it 'scoper should include all archived tickets when current_user is nil' do
      test_tkt = create_ticket({status: 5})
      stub_archived_lego_record(test_tkt.id)
      arch_tkt = Account.current.archived_tickets.find_by(ticket_id: test_tkt.id)
      expect(arch_tkt).should_not be_nil
      allow(User).to(receive(:current).and_return(nil))
      archival_concern_obj = Object.new.extend(ArchivalConcern)
      archived_tickets = archival_concern_obj.archival_scoper
      expect(@account.archived_tickets.size).to eql(archived_tickets.size)
    end

    it 'should list tickets with default sort order, when order not provided' do
      ticket_list = []
      3.times { ticket_list.append(create_ticket) }
      ticket_list[1].created_at = ticket_list[0].created_at + 5.seconds
      ticket_list[1].save
      ticket_list[2].created_at = ticket_list[1].created_at + 5.seconds
      ticket_list[2].save
      get :index, controller_params
      assert_response 200
      res = JSON.parse(response.body)['tickets']
      expect(res.first['id']).to eq(ticket_list.last.display_id)
      expect(res.second['id']).to eq(ticket_list.second.display_id)
      expect(res[2]['id']).to eq(ticket_list.first.display_id)
    end

    it 'should not throw 500 while using dependent and tags in ticket list view' do
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(create_priority_matrix)
      field_alias = "multi_#{@account.id}"
      flexifield_def_entry = FactoryBot.build(:flexifield_def_entry, flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id, flexifield_alias: "#{field_alias}", flexifield_name: 'ffs_09', flexifield_coltype: 'text', account_id: @account.id)
      flexifield_def_entry.save
      custom_field = FactoryBot.build(:ticket_field, account_id: @account.id, name: "#{field_alias}", field_type: 'nested_field', required: true, visible_in_portal: true, required_in_portal: true, required_for_closure: true, flexifield_def_entry_id: flexifield_def_entry.id)
      custom_field.save
      tickets_ids = []
      5.times do
        ticket = create_ticket({spam: false})
        tickets_ids << ticket.id
        stub_archived_lego_record(ticket.id)
      end
      params = { filter: 'all_tickets', query_hash: [{"condition": 'helpdesk_ticket_additional_data.ffs_09', "operator": 'is', "value": 'deleted', "ff_name": 'custom_dependent_1'}, { 'value': false, 'condition': 'spam', 'operator': 'is_in', 'type': 'custom_field' }, { 'value': 'Australia', 'condition': 'deleted', 'operator': 'is', 'type': 'custom_field' }, {'condition': 'helpdesk_tags', 'operator': 'is_in', 'ff_name': 'default', 'value': 'testtag1' }].to_json }
      stub_private_api
      result_hash = { 'total' => tickets_ids.count, 'results' => tickets_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      get :index, controller_params(params)
      assert_response 200
    ensure
      stub_public_api
      create_priority_matrix&.destroy
    end

    it 'should show archived tickets in ticket list view' do
      tickets_ids = []
      5.times do
        ticket = create_ticket({status: 5})
        tickets_ids << ticket.id
        stub_archived_lego_record(ticket.id)
      end
      params = {
        filter: 'archived_tickets',
        include: 'stats,responder,requester,ticket_status,group,ticket_states,department,itil_ticket',
        order_by: 'created_at',
        order_type: 'desc',
        page: '1',
        query_hash: ''
      }
      stub_private_api
      get :index, controller_params(params)
      assert_response 200
      response_hash = JSON.parse(response.body)
      assert_equal 5, response_hash['tickets'].count
    ensure
      stub_public_api
    end

    it 'should show archived ticket through public filter api' do
      tickets_ids = []
      5.times do
        ticket = create_ticket({status: 5})
        tickets_ids << ticket.id
        stub_archived_lego_record(ticket.id)
      end
      get :index, controller_params({ filter: 'archived'})
      assert_response 200
      response_hash = JSON.parse(response.body)
      assert_equal 5, response_hash['tickets'].count
    end

    it 'should not throw any error and show archived tickets when outgoing email failure feature enabled' do
      ticket = create_ticket({status: 5})
      stub_archived_lego_record(ticket.id)
      stub_private_api
      get :index, controller_params({ filter: 'archived_tickets', include: 'stats,responder,requester,ticket_status,group,ticket_states,department,itil_ticket', order_by: 'created_at', order_type: 'desc', page: '1', query_hash: '' })
      assert_response 200
      response_hash = JSON.parse(response.body)
      assert_equal 1, response_hash['tickets'].count
      assert_equal ticket.display_id, response_hash['tickets'].first['id']
    ensure
      stub_public_api
    end

    it 'should filter field with same name is archived in another workspace' do
      @primary_ws = Workspace.primary_workspace
      @secondary_ws = create_workspaces({primary: false})
      @primary_ws.make_current
      create_priority_matrix = PriorityMatrix.create(priority_values: {'3_3' => '4', '2_3' => '3'}, enabled: true)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(create_priority_matrix)
      @primary_ws.make_current
      field1 = create_custom_field_dropdown('test_custom_dropdown', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], nil, @primary_ws.display_id)
      field1.save
      ms_field = create_multiselect_dropdown_field(['India&nbsp;Bharat'])
      @secondary_ws.make_current
      field2 = create_custom_field_dropdown('test_custom_dropdown', ['Get Smart', 'Pursuit of Happiness', 'Armaggedon'], nil, @secondary_ws.display_id)
      field2.state = Helpdesk::TicketField::FIELD_STATES[:archived]
      field2.save
      tickets_ids = []
      ticket = create_ticket({workspace_id: @primary_ws.display_id})
      ticket.custom_field = {field1.name => 'Get Smart', ms_field.name => [ms_field.picklist_values.first.display_id]}
      ticket.save
      tickets_ids << ticket.id
      ticket2 = create_ticket({workspace_id: @primary_ws.display_id})
      ticket2.custom_field = {field1.name => 'Armaggedon'}
      ticket2.save
      params = { filter: 'all_tickets', include: 'multi_select_values', query_hash: [{'value': "#{@primary_ws.display_id}", 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['2'], 'condition': 'status', 'operator': 'is_in', 'type': 'default'}, {'value': ['Get Smart'], 'condition': 'test_custom_dropdown', 'type': 'custom_field', 'operator': 'is_in'}, {'value': 'six_months', 'condition': 'created_at', 'operator': 'is_greater_than', 'type': 'default' }].to_json }
      stub_private_api
      result_hash = { 'total' => tickets_ids.count, 'results' => tickets_ids}.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
      get :index, controller_params(params)
      assert_response 200
      response = parse_response @response.body
      assert_equal 1, response['tickets'].count
      expect(response['tickets'][0]['custom_fields'][ms_field.api_name]).to eq(['India Bharat'])
    ensure
      stub_public_api
    end

    it 'should throws error while render view for archived view' do
      tickets_ids = []
      5.times do
        ticket = create_ticket({status: 5})
        tickets_ids << ticket.id
        stub_archived_lego_record(ticket.id)
      end
      params = {
        filter: 'archived_tickets',
        include: 'stats,responder,requester,ticket_status,group,ticket_states,department,itil_ticket',
        order_by: 'created_at',
        order_type: 'desc',
        page: '1',
        query_hash: ''
      }
      allow(Config).to receive(:archival).and_return(nil)
      expect(controller).to receive(:render_view).and_raise('Exception occured')
      expect(NewRelic::Agent).to receive(:notice_error)
      stub_private_api
      get :index, controller_params(params)
      assert_response 500
      expect(JSON.parse(response.body)['message']).to eq('Something went wrong. Please try again later.')
    end

    it 'should include quantity in associated assets response' do
      quantity = Faker::Number.number(digits: 2)
      test_ticket = create_ticket(ticket_type: 'Service Request')
      config_item = create_config_item(
        name: 'Logitech Mouse',
        ci_type_id: @account.ci_types.consumable.id,
        level_field_attributes: {
          "quantity_#{@account.ci_types.consumable.id}" => quantity
        }
      )
      test_ticket.config_items << config_item

      cmdb_request = test_ticket.cmdb_requests.find_by(item_id: config_item.id)
      cmdb_request.integer_cr_01 = quantity
      cmdb_request.save!
      get :show, controller_params(id: test_ticket.display_id, include: 'assets')
      assert_response 200
      response = JSON.parse(@response.body)
      expect(response['ticket']['assets'].first['quantity']).to eq(quantity)
    end
  end

  it 'test_split_the_note_as_ticket' do

    allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
    Workspace.primary_workspace
    ws2 = create_workspaces({ primary: false })
    ws_pm = PriorityMatrix.first
    ws_pm.workspace_id = ws2.display_id
    ws_pm.save
    tkt = create_ticket({ workspace_id: ws2.display_id })
    @account.reload
    note_body = Faker::Lorem.sentence
    note = tkt.notes.build({ note_body_attributes: { body: note_body} , user_id: tkt.requester_id,
                             incoming: true, private: false})
    note.save_note
    @controller.instance_variable_set(:@note, note)
    @controller.instance_variable_set(:@source_ticket, tkt)
    @controller.safe_send(:create_ticket_from_note)
    @account.tickets.last.ticket_body.description_html.should =~ /#{note_body}/
  end

  it 'reopening ticket should update reopen count' do
    ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::CLOSED})
    # reopening ticket
    ticket.reload
    ticket.status = ::Ticket::TicketField::TicketStatus::OPEN
    ticket.save
    reports_hash = ticket.schema_less_ticket.reports_hash
    expect(reports_hash['reopened_count']).to be_eql(1)
  ensure
    ticket&.destroy
  end

  it 'should update ticket when unmandate BR is present' do
    stub_private_api
    desc_field_entry = Helpdesk::TicketField.find_by(name: 'description')
    desc_field_entry.update(required: true)
    sample_ticket = create_ticket({ status: 2 })
    allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
    allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
    allow_any_instance_of(Ticket::TicketsController).to receive(:check_privilege).and_return(true)
    create_business_rule({ rule_data: { action_data: { action: [{ name: ['description_html'], property: 'unmandate' }] }, condition_data: { all: nil } } })
    put :update, construct_params({ id: sample_ticket.display_id }, {description: nil})
    assert_response 200
  ensure
    stub_public_api
  end

  it 'should not update ticket if allowed_to_access fails' do
    stub_private_api
    sample_ticket = create_ticket({ status: 2 })
    allow(controller).to receive(:fetch_privileges).and_return([])
    allow_any_instance_of(Account).to receive(:agent_ticket_sharing?).and_return(true)
    allow(controller).to receive(:shared_ticket_allowed_api?).and_return(true)
    put :update, construct_params({ id: sample_ticket.display_id }, {description: nil})
    expect(response.status).to eq(403)
    expect(JSON.parse(response.body)['code']).to eq('access_denied')
  end

  it 'should not enqueue CollabUpdatesWorker when deprecated_team_huddle_flag is enabled' do
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
    sample_ticket = create_ticket(responder_id: @agent.id)
    result = sample_ticket.send(:send_to_collaboration, nil , nil, nil, nil)
    expect(result).to(eq(nil))
  end

  it 'should not enqueue CollabUpdatesWorker on agent reassign in tickets when deprecated_team_huddle_flag is enabled' do
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
    existing_job_count = CollabUpdatesWorker.jobs.count
    agent1 = add_test_agent
    agent2 = add_test_agent
    sample_ticket = create_ticket(responder_id: agent1.id)
    Sidekiq::Testing.inline! do
      expect(SidekiqWorker).not_to receive(:enqueue).with(CollabUpdatesWorker, anything)
      put(:update, construct_params(id: sample_ticket.display_id, ticket: {responder_id: agent2.id}))
    end
    assert_response(200)
    expect(CollabUpdatesWorker.jobs.count).to(eq(existing_job_count))
  end

  context 'when account mode is MSP', account_mode: :msp do
    let(:client1) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
    let(:client2) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
    let(:sample_ticket) { create_ticket(responder_id: nil, workspace_id: client1.display_id, requester_id: requester.id) }
    let(:requester) { add_new_user(@account, { workspace_id: client1.display_id }) }
    let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data] }) }
    let(:user_role_attributes1) do
      [
        { role_id: agent_data_role1.id, workspace_id: client1.display_id }
      ]
    end
    let(:user_role_attributes2) do
      [
        { role_id: agent_data_role1.id, workspace_id: client2.display_id }
      ]
    end
    let(:agent1) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes1 }) }
    let(:agent2) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes2 }) }

    before(:each) do
      allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
    end

    it 'should not update ticket to a responder who does not have access to the client' do
      put(:update, construct_params(id: sample_ticket.display_id, ticket: {responder_id: agent2.id}))
      expect(response).to have_http_status(:bad_request)
      expect(sample_ticket.reload.responder_id).to eq(nil)
      expect(parsed_response['errors'][0]['message']).to eq("User does not have access to the workspace ID - #{sample_ticket.workspace.display_id}")
    end

    it 'should update the ticket to a responder who has access to the client' do
      put(:update, construct_params(id: sample_ticket.display_id, ticket: {responder_id: agent1.id}))
      expect(response).to have_http_status(:ok)
      expect(sample_ticket.reload.responder_id).to eq(agent1.id)
    end

    it 'should return validation error when responder_id is invalid (responder does not exist)' do
      put(:update, construct_params(id: sample_ticket.display_id, ticket: {responder_id: 999_999_999}))
      expect(response).to have_http_status(:bad_request)
      expect(sample_ticket.reload.responder_id).to eq(nil)
    end
  end

  context 'when account mode is ITSM' do
    let(:workspace) { Workspace.primary_workspace }
    let(:workspace2) { create_workspace({ primary: false }) }
    let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
    let(:user_role_attributes1) do
      [
        { role_id: agent_data_role1.id, workspace_id: workspace2.display_id }
      ]
    end
    let(:agent) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes1 }) }
    let(:sample_ticket) { create_ticket(responder_id: nil, workspace_id: workspace.display_id) }
    let(:ticket_create_params) do
      ticket_params_hash.tap do |hash|
        hash[:workspace_id] = workspace.display_id
        hash[:responder_id] = agent.id
        hash[:type] = 'Incident'
        hash[:group_id] = nil
      end
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
    end

    it 'should not update the ticket to a responder who does not have access to the workspace' do
      put :update, construct_params(id: sample_ticket.display_id, ticket: {responder_id: agent.id})
      expect(response).to have_http_status(:bad_request)
      expect(sample_ticket.reload.responder_id).to eq(nil)
      expect(parsed_response['errors'][0]['message']).to eq("User does not have access to the workspace ID - #{sample_ticket.workspace.display_id}")
    end

    it 'should not create the ticket if the agent is not part of the workspace' do
      post :create, construct_params({}, ticket_create_params)
      expect(response).to have_http_status(:bad_request)
      expect(parse_response(response.body)['errors'].first['message']).to include("User does not have access to the workspace ID - #{workspace.display_id}")
    end

    it 'should return validation error when responder_id is invalid (responder does not exist)' do
      put :update, construct_params(id: sample_ticket.display_id, ticket: {responder_id: 999_999_999})
      expect(response).to have_http_status(:bad_request)
      expect(sample_ticket.reload.responder_id).to eq(nil)
    end
  end

  it 'should update ticket custom field if non-breaking space is present in choice field' do
    stub_private_api
    create_dropdown_field({ field_alias: "custom_non_breaking_#{@account.id}", choices: ['choice1 &amp;&nbsp;group &lt; choice1&nbsp;&amp; group'] })
    ms_dropdown_field = create_multiselect_dropdown_field(['India&nbsp;Bharat', 'Australia'])
    sample_ticket = create_ticket({ status: 2 })
    put :update, construct_params({ id: sample_ticket.display_id }, { custom_fields: { 'custom_non_breaking' => 'choice1 &amp;&nbsp;group &lt; choice1&nbsp;&amp; group', ms_dropdown_field.api_name => ['India&nbsp;Bharat'] } })
    result = JSON.parse(response.body)['ticket']
    expect(result['custom_fields']['custom_non_breaking']).to eq('choice1 &amp;&nbsp;group &lt; choice1&nbsp;&amp; group')
    expect(result['custom_fields'][ms_dropdown_field.api_name][0]).to eq('India&nbsp;Bharat')
    assert_response(200)
  end

  it 'should update ticket custom field and custom dropdown field choice value has value without any special html entity' do
    stub_private_api
    create_dropdown_field({ field_alias: "custom_non_breaking_#{@account.id}", choices: ['choice1'] })
    sample_ticket = create_ticket({ status: 2 })
    put :update, construct_params({ id: sample_ticket.display_id }, { custom_fields: { "custom_non_breaking": 'choice1' } })
    expect(JSON.parse(response.body)['ticket']['custom_fields']['custom_non_breaking']).to eq('choice1')
    assert_response(200)
  end

  it 'should not collab_agent_update_queue enqueue when deprecated_team_huddle_flag is enabled' do
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
    sample_ticket = create_ticket(responder_id: @agent.id)
    result = sample_ticket.send(:direct_sqs_push, nil , nil, nil, nil, :collaboration)
    expect(result).to(eq(nil))
  end

  it 'should enqueue collab_agent_update_queue when deprecated_team_huddle_flag is not enabled' do
    allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(false)
    expect($collab_agent_update_queue).to receive(:send_message).with(
      message_body: 'send ticket collab message',
      delay_seconds: 10
    )
    sample_ticket = create_ticket(responder_id: @agent.id)
    sample_ticket.send(:direct_sqs_push, nil , nil, 'send ticket collab message', nil, :collaboration)
  end

  it 'should list tickets when filtering with custom fields named as spam and deleted' do
    dropdown_field = create_custom_field_dropdown('spam', %w(Freshdesk Freshservice Freshrelease))
    dep_field = create_dependent_custom_field(%w(deleted deleted1 deleted2))
    nested_field = dep_field.nested_ticket_fields.first
    @account.tickets.reload.destroy_all
    multiple_tickets = tickets(5)
    ticket_ids = []
    multiple_tickets[0...3].each do |tkt|
      tkt.custom_field = {dropdown_field.name => 'Freshdesk', dep_field.name => 'Australia', nested_field.name => 'Sydney'}
      tkt.save
      ticket_ids << tkt.id
    end
    multiple_tickets[3...4].each do |tkt|
      tkt.custom_field = {dropdown_field.name => 'Freshservice', dep_field.name => 'USA', nested_field.name => 'California'}
      tkt.save
      ticket_ids << tkt.id
    end
    multiple_tickets[4...5].each do |tkt|
      tkt.custom_field = {dep_field.name => 'Australia'}
      tkt.save
      ticket_ids << tkt.id
    end
    params = {
      filter: 'all_tickets',
      query_hash: [
        { 'value': 'six_months', 'condition': 'created_at', 'operator': 'is_greater_than', 'type': 'default' },
        { 'value': 'Freshdesk', 'condition': 'spam', 'operator': 'is_in', 'type': 'custom_field' },
        { 'value': 'Australia', 'condition': 'deleted', 'operator': 'is', 'type': 'custom_field' },
        { 'value': 'Sydney', 'condition': 'deleted1', 'operator': 'is', 'type': 'custom_field' }
      ].to_json
    }
    stub_private_api
    result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
    req_client = Response.new('')
    req_client.status = 200
    req_client.body = result_hash
    allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
    get :index, controller_params(params)
    result = JSON.parse(response.body)
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
  ensure
    stub_public_api
    multiple_tickets.each(&:destroy)
    dropdown_field.destroy
    dep_field.destroy
  end

  it 'should have applied_business_hours for starter plan when operational hours is business hours' do
    @account.features.multiple_business_hours.destroy
    @account.features.customer_slas.destroy
    allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
    sample_ticket = create_ticket(status: 2)
    get :show, controller_params({ id: sample_ticket.display_id })
    result = JSON.parse(response.body)
    expect(result['ticket']['applied_business_hours']).not_to be_nil
  end

  it 'should unescape special characters in status choices' do
    stub_private_api

    new_status = 'Special & Character >'
    existing_status = @account.ticket_statuses.last
    status_field =  existing_status.ticket_field
    status_field.update_ticket_status({name: CGI::escapeHTML(new_status)},  @account.ticket_statuses.maximum(:position) + 1)
    existing_status.clear_workspace_statuses_cache
    DataVersion::Account.set(account_id: @account.id, entity: 'Helpdesk::TicketField')

    @controller.request.headers['Accept-Language'] = 'en'
    get :api_form_fields, params: construct_params({type: 'ticket', version: 'private'})[:params]
    assert_response(200)
    result = JSON.parse(response.body)['ticket_fields']
    result_status_field = result.select { |item| item['field_type'] == 'default_status' }.first
    statuses = result_status_field['choices'].collect { |choice| choice['value'] }
    expect(statuses.include?(new_status)).to be_truthy
  end

  it 'should unescape non-breaking space and present the response with space' do
    stub_private_api
    stub_api_translate
    create_dropdown_field({ field_alias: "custom_non_breaking_#{@account.id}", choices: ['choice1 &amp;&nbsp;group &gt; choice1&nbsp;&amp; group'] })
    DataVersion::Account.set(account_id: @account.id, entity: 'Helpdesk::TicketField')
    get :api_form_fields, params: construct_params({type: 'ticket', version: 'private'})[:params]
    assert_response(200)
    result = JSON.parse(response.body)
    expect(result['ticket_fields'].select { |field| field['label'] == "custom_non_breaking_#{@account.id}" }[0]['choices'][0]['label']).to eq('choice1 & group > choice1 & group')
  end

  it 'should call child_ticket_creation_allowed_in_it_ws with ba agent true' do
    ws2 = create_workspaces({ primary: false, template_type: 1 })
    tkt = create_ticket({ workspace_id: ws2.display_id })
    @account.reload
    @controller.instance_variable_set(:@parent_ticket, tkt)
    allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
    @controller.set_response!(ActionDispatch::Response.new)
    res = @controller.send(:child_ticket_creation_allowed_in_it_ws?)
    expect(JSON.parse(res)).to eq({ 'code' => 'access_denied', 'message' => 'You are not authorized to perform this action.' })
  end

  context 'Unassign agent when agent is not part of the new group :' do
    before(:each) do
      agent = add_test_agent
      @group = create_group_with_agents(@account, { agent_list: [agent.id] })
      @new_group = create_group(@account)
      @test_tkt = create_ticket({ status: 1, source: 2, responder_id: agent.id }, @group)
      @test_tkt.reload
    end

    context 'succeeds' do
      after(:each) do
        @test_tkt.reload
        expect(@test_tkt.responder_id).to be_nil
        expect(@test_tkt.group_id).to eql(@new_group.id)
      end

      it 'when agent field is not mandatory, agent id should be nullified' do
        put :update, construct_params({ id: @test_tkt.display_id }, { group_id:  @new_group.id} )
        @result = JSON.parse(response.body)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'when agent field is mandatory through form fields and bypass mandatory is true' do
        agent_field = Helpdesk::TicketField.find_by(field_type: 'default_agent')
        initial_val = agent_field.required
        agent_field.update(required: true)
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
        put :update, construct_params({ id: @test_tkt.display_id, bypass_mandatory: 'true' }, { group_id: @new_group.id } )
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        agent_field.update(required: initial_val)
      end

      it 'when agent_field is mandatory through business rules and form fields when bypass_mandatory is true' do
        create_business_rule({rule_type: 1, form_type: 2})
        agent_field = Helpdesk::TicketField.find_by(field_type: 'default_agent')
        initial_val = agent_field.required
        agent_field.update(required: true)
        allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
        allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
        put :update, construct_params({ id: @test_tkt.display_id, bypass_mandatory: 'true'}, { group_id: @new_group.id } )
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        @business_rule.destroy
        agent_field.update(required: initial_val)
      end

      it 'when agent field is mandatory through form fields but unmandated through business rules' do
        create_business_rule({rule_data: {action_data: {action: [{name: ['responder_id'], property: 'unmandate'}]}, condition_data: {all: nil}}, rule_type: 3, form_type: 2})
        agent_field = Helpdesk::TicketField.find_by(field_type: 'default_agent')
        initial_val = agent_field.required
        agent_field.update(required: true)
        put :update, construct_params({ id: @test_tkt.display_id}, { group_id: @new_group.id } )
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      ensure
        agent_field.update(required: initial_val)
        @business_rule.destroy
      end
    end

    context 'fails' do
      after(:each) do
        result = JSON.parse(response.body)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['errors'][0]['field']).to eql('agent_group_id')
      end

      it 'when agent field is mandatory through form fields' do
        agent_field = Helpdesk::TicketField.find_by(field_type: 'default_agent')
        initial_val = agent_field.required
        agent_field.update(required: true)
        put :update, construct_params({ id: @test_tkt.display_id }, { group_id: 2 } )
      ensure
        agent_field.update(required: initial_val)
      end

      it 'fails when agent_field is mandatory through business rules even when agent field is non-mandatory' do
        create_business_rule
        agent_field = Helpdesk::TicketField.find_by(field_type: 'default_agent')
        initial_val = agent_field.required
        agent_field.update(required: false)
        put :update, construct_params({ id: @test_tkt.display_id}, { group_id: 2 } )
      ensure
        @business_rule.destroy
        agent_field.update(required: initial_val)
      end
    end
  end

  context 'v2 create API' do
    it 'should not create a ticket if cc_emails is passed nil' do
      params = { description: 'Details about the issue...',
                 subject: 'Support Needed...',
                 email: 'tom@outerspace.com',
                 priority: 1,
                 status: 2,
                 cc_emails: nil }
      post :create, construct_params(params)
      result = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(result['errors'][0]['field']).to eql('cc_emails')
      expect(result['errors'][0]['message']).to eql('The value provided is of type Null.It should be of type Array')
    end

    it 'should create a ticket of type Major Incident via public api' do
      params = { description: 'Details about the issue...',
                 subject: 'Support Needed...',
                 email: 'tom@outerspace.com',
                 priority: 1,
                 status: 2,
                 type: 'Major Incident'}
      post :create, construct_params(params)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should get a ticket of type Major Incident via public api' do
      Current::MajorIncident.mim_event!
      sample_mi = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT})
      get :show, controller_params({ id: sample_mi.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should get  public show should return skill' do
      allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
      @skill = account.skills.new(intent: 'issue', entities: 'macbook, window, laptop')
      @skill.save
      stub_public_api
      Current::MajorIncident.mim_event!
      sample_mi = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT})
      get :show, controller_params({ id: sample_mi.display_id, include: 'skill' })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    # TODO: Temporary spec for blueprinter_options condition. Can be removed later
    it 'blueprinter_options condition' do
      ticket = create_ticket(ticket_type: (TicketConstants::INCIDENT))

      controller.instance_variable_set(:@item, ticket)
      allow(controller).to receive(:action_name).and_return('index')
      allow(controller).to receive(:show?).and_return(false)
      allow(controller).to receive(:update?).and_return(false)
      allow(controller).to receive(:create?).and_return(false)

      options = controller.send(:blueprinter_options)

      expect(options).to be_a(Hash)
      expect(options).to have_key(:mapping)
      expect(options).not_to have_key(:sideload_options)
    end

    it 'should update a MI specific field via public api' do
      Current::MajorIncident.mim_event!
      sample_mi = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT})
      put :update, construct_params({ id: sample_mi.display_id }, { custom_fields: { "major_incident_type": 'Full outage' } })
      response_data = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_data['ticket']['custom_fields']['major_incident_type']).to eq('Full outage')
    end

    it 'should delete a ticket of type Major Incident via public api' do
      Current::MajorIncident.mim_event!
      sample_mi = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT})
      delete :destroy, controller_params({ id: sample_mi.display_id })
      expect(response).to have_http_status(204)
    end
  end
  # update API testcase starts.

  describe '#create' do

    context 'ticket API v2' do

      it 'should allow description with nil value when it is not manadatory field' do
        desc_field_entry = Helpdesk::TicketField.find_by(name: 'description')
        desc_field_entry.update(required: false)
        params = ticket_params_hash.merge(description: nil)
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        desc_field_entry.update(required: true)
      end

      it 'should not allow description with nil value when it is manadatory field' do
        params = ticket_params_hash.merge(description: nil)
        post :create, construct_params({}, params)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create ticket with comma seperated tag values' do
        tags = ["#{Faker::Name.name},#{Faker::Name.name}"]
        params = ticket_params_hash.merge(tags: tags)
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)
        expect(response_data['ticket']['tags']).to eq(tags)
      end

      it 'should create ticket with sender email when email is given with uppercase letters in it' do
        params = ticket_params_hash
        user = add_new_user(@account)
        email = Faker::Internet.email
        user.user_emails.build(email: "test.#{email}")
        user.save
        params[:email] = "Test.#{email}"
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)
        expect(response_data['ticket']['requester_id']).to eq(user.id)
        ticket = account.tickets.find_by(display_id: response_data['ticket']['id'])
        expect(ticket.sender_email).to eq("test.#{email}")
      end

      it 'should create ticket with type as SR' do
        params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>')
        params[:type] = 'Service Request'
        before_count = @account.tickets.count
        post :create, construct_params({}, params)
        expect(@account.tickets.count).to eql(before_count + 1)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should return empty array account id as nil' do
        allow(Account).to(receive(:current).and_return(nil))
        result = Ticket::TicketsValidationHelper.ticket_type_values
        expect(result).to(eq([]))
      end

      it 'should create ticket with asset' do
        asset = @account.ci_types.sample.config_items.create(name: Faker::Name.name)
        post :create, construct_params({}, ticket_params_hash.merge({ assets: [{ display_id: asset.display_id }] }))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['ticket']['assets'][0]['display_id']).to be_eql(asset.display_id)
      ensure
        asset.destroy
      end

      it 'should create ticket with asset when display is sent as string' do
        asset = @account.ci_types.sample.config_items.create(name: Faker::Name.name)
        post :create, construct_params({}, ticket_params_hash.merge({ assets: [{ display_id: "#{asset.display_id}"}, { display_id: nil }] }))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['ticket']['assets'][0]['display_id']).to be_eql(asset.display_id)
      ensure
        asset.destroy
      end

      it 'should create ticket when asset value is empty' do
        post :create, construct_params({}, ticket_params_hash.merge({ assets: nil }))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create ticket when asset display id is empty' do
        post :create, construct_params({}, ticket_params_hash.merge({ assets: [{ display_id: nil }] }))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create ticket with asset when invalid asset param is sent' do
        post :create, construct_params({}, ticket_params_hash.merge({ assets: [{ display_id: [Time.now.to_i] }] }))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create ticket with impacted services' do
        serv = create_config_item(ci_type_id: @account.ci_types.services.id)
        post :create, construct_params({}, ticket_params_hash.merge({ impacted_services: [{ display_id: serv.display_id }] }))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['ticket']['impacted_services'][0]['display_id']).to be_eql(serv.display_id)
      ensure
        serv.destroy
      end

      it 'should create ticket with impacted services when is sent as string' do
        serv = create_config_item(ci_type_id: @account.ci_types.services.id)
        post :create, construct_params({}, ticket_params_hash.merge({ impacted_services: [{ display_id: "#{serv.display_id}"}, { display_id: nil }]}))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        result = JSON.parse(response.body)
        expect(result['ticket']['impacted_services'][0]['display_id']).to be_eql(serv.display_id)
      ensure
        serv.destroy
      end

      it 'should create ticket when impacted services value is empty' do
        post :create, construct_params({}, ticket_params_hash.merge({ impacted_services: nil }))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create ticket when impacted services display id is empty' do
        post :create, construct_params({}, ticket_params_hash.merge({ impacted_services: [{ display_id: nil }] }))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create ticket with impacted services when invalid impacted param is sent' do
        post :create, construct_params({}, ticket_params_hash.merge({ impacted_services: [{ display_id: [Time.now.to_i] }] }))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create if ticket type is not Incident for nonesm account' do
        params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>')
        params[:type] = 'Service Request'
        before_count = @account.tickets.count
        post :create, construct_params({}, params)
        expect(@account.tickets.count).to eql(before_count + 1)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create ticket when 2nd level is nil but third is present in default category values' do
        params = ticket_params_hash
        params.merge!({category: 'Category', item_category: 'Item'})
        post :create, construct_params({}, params)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create ticket when 2nd level is nil but third is present in nested custom field values' do
        create_dependent_custom_field(%w(test_level1 test_level2 test_level3))
        Account.current.clear_ticket_fields_from_cache
        params = ticket_params_hash
        params[:custom_fields] = {'test_level1': 'Australia', 'test_level3': 'Sydney'}
        post :create, construct_params({}, params)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create a ticket with associated assets' do
        ci = @account.ci_types.sample.config_items.create(name: Faker::Name.name)
        params = ticket_params_hash.merge(associate_ci: { name: ci.name })
        post :create, construct_params({}, params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['assets'][0]['display_id']).to eql(ci.display_id)
      end

      it 'should thrown invalid asset error if asset name is invalid' do
        params = ticket_params_hash.merge(associate_ci: { name: Faker::Name.name })
        post :create, construct_params({}, params)
        assert_response 403
        result = JSON.parse(response.body)
        expect(result['code']).to eq('inaccessible_or_invalid_asset')
        expect(result['message']).to eq('Either you do not have access to the item or it does not exist')
      end

      it 'should create a ticket with custom paragraph' do
        custom_field = create_custom_field("test_custom_paragraph_#{Time.now.to_i}", 'paragraph')
        @account.clear_ticket_fields_from_cache
        custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
        ticket_params = ticket_params_hash
        test_content = Faker::Lorem.paragraph
        ticket_params['custom_fields'] = { custom_field_name => test_content }
        @account.reload
        post :create, construct_params({}, ticket_params)
        result = JSON.parse(response.body)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(result['ticket']['custom_fields'][custom_field_name]).to be_eql(test_content)
      ensure
        custom_field&.destroy
      end

      it 'should not create a ticket with custom paragraph when exceeds max length' do
        custom_field = create_custom_field("test_custom_paragraph_#{Time.now.to_i}", 'paragraph')
        @account.clear_ticket_fields_from_cache
        custom_field_name = custom_field.name.split('_')[(0...-1)].join('_')
        ticket_params = ticket_params_hash
        test_content = 'A' * (ApiConstants::MAX_LENGTH_TEXT + 1)
        ticket_params['custom_fields'] = { custom_field_name => test_content }
        @account.reload
        post :create, construct_params({}, ticket_params)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        match_json([bad_request_error_pattern(custom_field_name, :'Has 65536 characters, it can have maximum of 65535 characters')])
      ensure
        custom_field&.destroy
      end

      it 'should not create a new ticket with invalid value for custom multiselect dropdown field' do
        @account.ticket_fields.custom_fields.destroy_all
        # invalid values => invalid_str, int, list, hash (having different fields for catching all in single spec)
        int_msf = create_multiselect_dropdown_field
        invalid_str_msf = create_multiselect_dropdown_field
        list_msf = create_multiselect_dropdown_field
        hash_msf = create_multiselect_dropdown_field
        now = (Time.now.to_f * 1000).to_i
        params = {  email: Faker::Internet.email,
                    subject: "New Ticket #{now}",
                    description: Faker::Lorem.sentence,
                    status: 2,
                    priority: 1,
                    custom_fields: {
                      "#{int_msf.api_name}" => [1],
                      "#{invalid_str_msf.api_name}" => ['invalid_value'],
                      "#{list_msf.api_name}" => [%W(a b)],
                      "#{hash_msf.api_name}" => [{field: 'v'}],
                    },
                    version: 'private'
        }
        response = post :create, construct_params(params)
        res = JSON.parse(response.body)
        assert_response(400)
        (0..3).each do |i|
          assert_includes(res.dig('errors', i, 'message'), 'It should be one of these values:')
        end
        @account.ticket_fields.all_custom_fields.destroy_all
      end

      it 'should not create a ticket when custom fields is invalid datatype' do
        ticket_params = ticket_params_hash
        ticket_params['custom_fields'] = 'test=1'
        post :create, construct_params({}, ticket_params)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update ticket with lf field and dropdown choice as empty string' do
        stub_public_api
        allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
        field_choices = Account.current.cmdb_locations.select(:id).first
        dropdown_field = create_custom_field_dropdown(Faker::Lorem.word, ['First Choice', 'Second Choice']).field_display_name
        lookup_field = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field'}).field_display_name
        sample_ticket = fetch_ticket
        params = { description: Faker::Lorem.word, custom_fields: { lookup_field => field_choices.id, dropdown_field => '' } }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update ticket with lf field and multiselect_dropdown_field value as empty string' do
        stub_public_api
        allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
        field_choices = Account.current.cmdb_locations.select(:id).first
        multi_dropdown_field = create_multiselect_dropdown_field.field_display_name
        lookup_field = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field'}).field_display_name
        sample_ticket = fetch_ticket
        params = { description: Faker::Lorem.word, custom_fields: { lookup_field => field_choices.id, multi_dropdown_field => '' } }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not allow to create a ticket with deactivated user in a user lookup field' do
        stub_public_api
        allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_inactive_usr_lookup?).and_return(true)
        user = @account.users.where.not(id: @agent.id).sample
        user.deleted = true
        user.save(validate: false)
        lookup_field = create_ticket_lookup_field({data_source: 4, field_alias: 'custom_lookup_field'})
        params = { description: Faker::Lorem.word, custom_fields: { lookup_field.field_display_name => user.id } }
        post :create, construct_params({}, ticket_params_hash.merge(params))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        resp = JSON.parse(response.body)
        expect(resp['errors'][0]['field']).to eq(lookup_field.field_display_name)
        expect(resp['errors'][0]['message']).to eq('Invalid value')
      end

      it 'should not throw error if a ticket is created already with deactivated user in a user lookup field and updated with the same' do
        stub_public_api
        allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_inactive_usr_lookup?).and_return(true)
        user = @account.users.where.not(id: @agent.id).sample
        lookup_field = create_ticket_lookup_field({data_source: 4, field_alias: 'custom_lookup_field'})
        params = { description: Faker::Lorem.word, custom_fields: { lookup_field.field_display_name => user.id } }
        user.deleted = true
        user.save(validate: false)
        sample_ticket = fetch_ticket
        sample_ticket.additional_data.send("#{lookup_field.prefered_ff_col}=", user.id)
        sample_ticket.additional_data.save(validate: false)
        sample_ticket.reload
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should update ticket with lf field and text field value as empty string' do
        stub_public_api
        allow_any_instance_of(Account).to receive(:ticket_lookup_field?).and_return(true)
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
        field_choices = Account.current.cmdb_locations.select(:id).first
        custom_text_field = create_custom_field(Faker::Lorem.word, 'text').field_display_name
        lookup_field = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field'}).field_display_name
        sample_ticket = fetch_ticket
        params = { description: Faker::Lorem.word, custom_fields: { lookup_field => field_choices.id, custom_text_field => '' } }
        put :update, construct_params({ id: sample_ticket.display_id }, params)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create a ticket when impacted_services param is invalid' do
        ticket_params = ticket_params_hash
        ticket_params['impacted_services'] = [{ display_id: [1, 2] }]
        post :create, construct_params({}, ticket_params)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create a ticket if invalid date value passed for created_at' do
        ticket_params = ticket_params_hash
        ticket_params[:created_at] = ''
        post :create, construct_params({}, ticket_params)
        resp = JSON.parse(response.body)
        expect(resp['errors'][0]['field']).to eq('created_at')
        expect(resp['errors'][0]['message']).to eq('Invalid date time fields: created_at invalid timestamp')
        assert_response 400
      end

      it 'should create a ticket if valid timestamp passed for created_at field' do
        ticket_params = ticket_params_hash
        ticket_params[:created_at] = '2020-01-01'
        post :create, construct_params({}, ticket_params)
        resp = JSON.parse(response.body)
        created_ticket = Helpdesk::Ticket.find_by(display_id: resp['ticket']['id'])
        expect(created_ticket.ticket_states.created_at).to eq(Time.zone.parse('2020-01-01'))
        expect(resp['ticket'].present?).to be_truthy
        assert_response 201
      end

      context 'skill key validate' do
        before do
          allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
          @skill = account.skills.new(intent: 'issue', entities: 'macbook, window, laptop')
          @skill.save
        end

        it 'should create ticket with skill should show nil' do
          ticket_params = ticket_params_hash
          post :create, construct_params({}, ticket_params)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['ticket']['skill']).to be_nil
        end

      end

      context '#bypass mandatory' do
        it 'should not update default fields in ticket with bypassing_mandatory_fields_check for private api' do
          sample_ticket = fetch_ticket
          stub_private_api
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'true' }, ticket_params_hash.except(:tags))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          sample_ticket&.destroy
        end

        it 'should update default fields in ticket with bypassing_mandatory_fields_check' do
          desc_field_entry = Helpdesk::TicketField.find_by(name: 'description')
          initial_val = desc_field_entry.required
          desc_field_entry.update(required: true)
          sample_ticket = fetch_ticket
          params_hash = ticket_params_hash.merge(description: nil)
          mock_admin_user
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'true' }, params_hash.except(:tags))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          desc_field_entry.update(required: initial_val)
          sample_ticket&.destroy
        end

        it 'should not update default fields in ticket with bypassing_mandatory_fields_check when user is not admin' do
          desc_field_entry = Helpdesk::TicketField.find_by(name: 'description')
          initial_val = desc_field_entry.required
          desc_field_entry.update(required: true)
          sample_ticket = fetch_ticket
          params_hash = ticket_params_hash.merge(description: nil)
          allow_any_instance_of(User).to receive(:is_account_admin?).and_return(false)
          allow_any_instance_of(User).to receive(:is_admin?).and_return(false)
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'true' }, params_hash.except(:tags))
          expect(response).to have_http_status(403)
        ensure
          desc_field_entry.update(required: initial_val)
          sample_ticket&.destroy
        end

        it 'should update default fields in ticket without bypassing_mandatory_fields_check' do
          desc_field_entry = Helpdesk::TicketField.find_by(name: 'description')
          initial_val = desc_field_entry.required
          desc_field_entry.update(required: true)
          sample_ticket = fetch_ticket
          params_hash = ticket_params_hash.merge(description: nil)
          mock_admin_user
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'false'},  params_hash.except(:tags))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          desc_field_entry.update(required: initial_val)
          sample_ticket&.destroy
        end

        it 'should update custom fields in ticket with bypassing_mandatory_fields_check' do
          custom_text_field = create_custom_field(Faker::Lorem.word, 'text')
          custom_text_field.required = true
          custom_text_field.save
          sample_ticket = fetch_ticket
          params_hash = ticket_params_hash
          mock_admin_user
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'true'},  params_hash.except(:tags))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          sample_ticket&.destroy
          custom_text_field&.destroy
        end

        it 'should update custom fields in ticket without bypassing_mandatory_fields_check failure' do
          custom_text_field = create_custom_field(Faker::Lorem.word, 'text')
          custom_text_field.required = true
          custom_text_field.save
          sample_ticket = create_ticket(ticket_params_hash)
          params_hash = ticket_params_hash
          mock_admin_user
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'false'},  params_hash.except(:tags))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          sample_ticket&.destroy
          custom_text_field&.destroy
        end

        it 'should update custom fields in ticket without bypassing_mandatory_fields_check success' do
          custom_text_field = create_custom_field(Faker::Lorem.word, 'text')
          custom_text_field.required = true
          custom_text_field.save
          sample_ticket = create_ticket(ticket_params_hash)
          params_hash = ticket_params_hash.merge(custom_fields:{"#{custom_text_field.label}": 'sample_text'})
          mock_admin_user
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'false'},  params_hash.except(:tags))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          sample_ticket&.destroy
          custom_text_field&.destroy
        end

        it 'should update fields in ticket with business rules in place with bypassing_mandatory_fields_check success' do
          create_business_rule
          sample_ticket = create_ticket(ticket_params_hash)
          params_hash = ticket_params_hash.merge(group_id: nil)
          mock_admin_user
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'true'},  params_hash.except(:tags))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          destroy_business_rule
          sample_ticket&.destroy
        end

        it 'should update fields in ticket with business rules in place without bypassing_mandatory_fields_check failure' do
          create_business_rule
          sample_ticket = create_ticket(ticket_params_hash)
          params_hash = ticket_params_hash.merge(group_id: nil)
          mock_admin_user
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'false'},  params_hash.except(:tags))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          response_data = JSON.parse(response.body)
          response_data = response_data['errors'][0]
          expect(response_data['message']).to be_eql('Business Rules Violated - Group is required')
        ensure
          destroy_business_rule
          sample_ticket&.destroy
        end

        it 'should update fields in ticket with business rules in place without bypassing_mandatory_fields_check success' do
          create_business_rule
          sample_ticket = create_ticket(ticket_params_hash)
          params_hash = ticket_params_hash
          mock_admin_user
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: 'false'},  params_hash.except(:tags))
          expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        ensure
          destroy_business_rule
          sample_ticket&.destroy
        end

        it 'should not update fields in ticket with bypassing_mandatory_fields_check value is invalid' do
          sample_ticket = create_ticket(ticket_params_hash)
          params_hash = ticket_params_hash
          mock_admin_user
          put :update, construct_params({ id: sample_ticket.display_id,  bypass_mandatory: "true/#{Time.now.to_i}"},  params_hash.except(:tags))
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('bypass_mandatory', nil, append_msg: 'It should be of type Boolean', code: :datatype_mismatch)])
        ensure
          sample_ticket&.destroy
        end
      end

      it 'should throw a validation error when invalid workspace_id is being passed' do
        ticket_params = ticket_params_hash
        ticket_params[:workspace_id] = 'Test'
        ticket_params[:type] = 'Major Incident'
        post :create, construct_params({}, ticket_params)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        error_message = parsed_response['errors'][0]
        expect(error_message['field']).to eq('workspace')
        expect(error_message['code']).to eq('invalid_value')
        expect(assigns(:is_valid)).to eq false
      end

      context 'when account mode is MSP', account_mode: :msp do
        before { stub_public_api }

        context 'when invalid/non-existent workspace_id is passed' do
          it 'should throw a validation error' do
            ticket_params = ticket_params_hash
            ticket_params[:workspace_id] = Faker::Number.number(digits: 10)
            post :create, construct_params({}, ticket_params)
            expect(response).to have_http_status(:bad_request)
            error_message = parsed_response['errors'][0]
            expect(error_message['field']).to eq('workspace_id')
            expect(error_message['code']).to eq('invalid_value')
            expect(assigns(:is_valid)).to be_falsey
          end
        end

        context 'when valid workspace_id is passed' do
          let(:new_ws) { create_workspaces({ template_type: 1 }) }
          let!(:requester) { add_new_user(@account, workspace_id: new_ws.display_id) }

          context 'when workspace_id does not have email domain restriction' do
            context 'when contact belongs to the workspace' do
              it 'should create a ticket successfully' do
                ticket_params = ticket_params_hash.tap do |params|
                  params[:workspace_id] = new_ws.display_id
                  params[:requester_id] = requester.id
                end
                post :create, construct_params({}, ticket_params)
                expect(response).to have_http_status(:created)
                expect(parsed_response['ticket']['workspace_id']).to eq(new_ws.display_id)
                expect(parsed_response['ticket']['requester_id']).to eq(requester.id)
              end
            end
          end
        end
      end
    end

    context 'private ticket API' do

      before(:each) do
        stub_private_api
      end

      it 'should create ticket with comma seperated tag values from UI' do
        tags = ["#{Faker::Name.name},#{Faker::Name.name}"]
        params = ticket_params_hash.merge(tags: tags)
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)
        expect(response_data['ticket']['tags']).to eq(tags)
      end

      # section fields stale entries scenario
      it 'should create ticket with parent ticket fields not present' do
        set_authorization_nil
        ticket_field = create_section_field({ name: "test_section_stale_#{Time.now.to_i}" })
        Account.current.clear_ticket_fields_from_cache
        ticket_field.destroy
        params = ticket_params_hash
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should not create ticket with child section field having value but parent field as null' do
        set_authorization_nil
        ticket_field = create_section_field({ name: "test_section_stale_#{Time.now.to_i}", field_type: 'checkbox' })
        Account.current.clear_ticket_fields_from_cache
        params = ticket_params_hash
        params[:custom_fields][ticket_field.sections.first.section_fields[0].base_field.api_name] = true
        post :create, construct_params({}, params)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create ticket with parent section not present' do
        set_authorization_nil
        ticket_field = create_section_field({ name: "test_section_stale_#{Time.now.to_i}" })
        ticket_field.sections.first.delete
        Account.current.clear_ticket_fields_from_cache
        params = ticket_params_hash
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create ticket with type as Service Request' do
        params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', type: 'Service Request')
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should unescape double space (&nbsp;) for description body while creating ticket' do
        params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test&nbsp; desc</b>')
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        ticket = Account.current.tickets.find_by(display_id: parsed_response['ticket']['id'])
        expect(ticket.ticket_body.description).to eq('test  desc')
      end

      it 'should create ticket without passing type - Incident' do
        set_authorization_nil
        params = ticket_params_hash
        params.delete(:type)
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)['ticket']
        expect(response_data['subject']).to eql(params[:subject])
        expect(response_data['requested_for_id']).to eql(User.find_by(email: params[:email]).id)
      end

      it 'should create SR and requested_for_id nil' do
        set_authorization_nil
        params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', type: 'Service Request')
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)['ticket']
        expect(response_data['subject']).to eql(params[:subject])
        expect(response_data['requested_for_id']).to eql(User.find_by(email: params[:email]).id)
      end

      it 'should create SR with existing requested_for_email' do
        set_authorization_nil
        user = add_new_user(@account)
        params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', email: user.email, type: 'Service Request', requested_for_email: user.email)
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)['ticket']
        expect(response_data['subject']).to eql(params[:subject])
        expect(response_data['requested_for_id']).to eql(user.id)
      end

      it 'should create SR with random requested_for_email' do
        set_authorization_nil
        requested_for_email = Faker::Internet.email
        params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', email: requested_for_email, type: 'Service Request', requested_for_email: requested_for_email)
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)['ticket']
        expect(response_data['subject']).to eql(params[:subject])
        expect(response_data['requested_for_id']).to eql(User.find_by(email: requested_for_email).id)
      end

      it 'should create SR with existing requested_for_id' do
        set_authorization_nil
        user = add_new_user(@account)
        params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', email: user.email, type: 'Service Request', requested_for_id: user.id)
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)['ticket']
        expect(response_data['subject']).to eql(params[:subject])
        expect(response_data['requested_for_id']).to eql(user.id)
      end

      it 'should not create SR with random requested_for_id' do
        set_authorization_nil
        params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>', type: 'Service Request', requested_for_id: Faker::Number.number(digits: 5).to_i)
        post :create, construct_params({}, params)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)
        expect(response_data['description']).to eql('Validation failed')
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('requested_for_id', 'Invalid requested for', code: :invalid_value)])
      end

      it 'should not create SR with invalid requested_for_email format' do
        set_authorization_nil
        params = ticket_params_hash.merge(requested_for_email: 'test@', type: 'Service Request')
        post :create, construct_params({}, params)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_data = JSON.parse(response.body)
        expect(response_data['description']).to eql('Validation failed')
        expect(response_data['errors']).to match_json_expression([bad_request_error_pattern('requested_for_email', "It should be in the 'valid email address' format")])
      end

      it 'should create SR with requested_for_email with firstname lastname' do
        set_authorization_nil
        email = Faker::Internet.email
        first_name = Faker::Name.first_name
        last_name = Faker::Name.last_name
        params = ticket_params_hash.merge(requested_for_email: "#{first_name} #{last_name} <#{email}>", type: 'Service Request')
        post :create, construct_params({}, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        tkt = @account.tickets.find_by(subject: params[:subject])
        expect(tkt.requested_for_user.email).to eql(email)
        expect(tkt.requested_for_user.name).to eql("#{first_name} #{last_name}")
        expect(tkt.requested_for_user.first_name).to eql(first_name)
        expect(tkt.requested_for_user.last_name).to eql(last_name)
      end

      it 'should create ticket and push custom event to Interstellar' do
        allow(Rails.env).to receive(:production?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        key = Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id }
        BaseRedis.remove_key(key)
        Sidekiq::Worker.clear_all
        post :create, construct_params({}, ticket_params_hash)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(Sidekiq::Queues.jobs_by_worker['Interstellar::CustomEventsWorker'].first['args'].first['ticket']).to eq(true)
        expect((BaseRedis.get_expiry(key) != -1)).to be_truthy
        expect(BaseRedis.get_key(key).to_i).to eq(2**FreshmarketerConcern::FM_EVENT_MAPPINGS['ticket'])
      end

      it 'should create ticket and not push custom event to Interstellar when value is already there in redis' do
        allow(Rails.env).to receive(:production?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        key = Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id }
        BaseRedis.remove_key(key)
        BaseRedis.set_key(key, 2**FreshmarketerConcern::FM_EVENT_MAPPINGS['ticket'])
        post :create, construct_params({}, ticket_params_hash)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(Sidekiq::Queues.jobs_by_worker['Interstellar::CustomEventsWorker']).to eq([])
        expect(BaseRedis.get_key(key).to_i).to eq(2**FreshmarketerConcern::FM_EVENT_MAPPINGS['ticket'])
      end

      it 'should create ticket and push high intent event to Interstellar' do
        allow(Rails.env).to receive(:production?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        key = Redis::RedisKeys::INTENT_SENT_TO_INTERSTELLAR % { account_id: @account.id }
        BaseRedis.remove_key(key)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post :create, construct_params({}, ticket_params_hash)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          job = Sidekiq::Queues.jobs_by_queue['lightweight_low'].detect { |i| i['class'].eql?('Interstellar::SubscriptionEventsWorker') }
          expect(job).to be_present
          expect(BaseRedis.get_key(key)).to eq('true')
        end
      end

      it 'should create ticket and not push high intent event to Interstellar when the flag is already set in redis' do
        allow(Rails.env).to receive(:production?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        key = Redis::RedisKeys::INTENT_SENT_TO_INTERSTELLAR % { account_id: @account.id }
        BaseRedis.set_key(key, true)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          post :create, construct_params({}, ticket_params_hash)
          expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
          job = Sidekiq::Queues.jobs_by_queue['lightweight_low'].detect { |i| i['class'].eql?('Interstellar::SubscriptionEventsWorker') }
          expect(job).not_to be_present
        end
      end

      it 'should show requester in the response' do
        test_ticket = create_ticket(ticket_type: 'Service Request')
        get :show, controller_params(id: test_ticket.display_id, include: 'requester')
        assert_response 200
        response = JSON.parse(@response.body)
        expect(response['ticket']['requester'].key?('departments')).to eq(true)
      end

      context 'when account is in MSP mode', account_mode: :msp do
        context 'when client is inactive' do
          let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:inactive]) }
          let(:params) do
            ticket_params_hash.tap do |hash|
              hash[:workspace_id] = client.display_id
              hash[:responder_id] = nil
              hash[:type] = 'Incident'
              hash[:group_id] = nil
            end
          end

          context 'when existing user email is given' do
            before do
              user = add_new_user(@account, { email: params[:email] })
              client.workspace_users.create(user_id: user.id)
            end

            it 'creates a ticket with spam as true' do
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response.dig('errors', 0, 'message')).to be_eql('The given client (workspace_id) is inactive')
            end
          end

          context 'when existing user email is not given' do
            it 'does not create a ticket' do
              post :create, construct_params({}, params)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response.dig('errors', 0, 'message')).to be_eql('The given client (workspace_id) is inactive')
            end
          end
        end

        context 'when client is active' do
          let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
          let(:params) do
            ticket_params_hash.tap do |hash|
              hash[:workspace_id] = client.display_id
              hash[:responder_id] = nil
              hash[:type] = 'Incident'
              hash[:group_id] = nil
            end
          end

          it 'creates a ticket with spam as false' do
            post :create, construct_params({}, params)
            expect(response).to have_http_status(:created)
            expect(parsed_response['ticket']['spam']).to be_falsey
          end

          context 'when blocked contact creates a ticket' do
            before do
              allow_any_instance_of(User).to receive(:blocked?).and_return(true)
            end

            it 'should not create ticket and return error message' do
              post :create, construct_params({}, params)
              expect(response.status).to eq(400)
              expect(parse_response(response.body)['errors'].first['message']).to include('is blocked and cannot be used for creating tickets.')
            end
          end
        end

        context 'ticket creation when user is not part the client' do
          let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
          let(:client2) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
          let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
          let(:user_role_attributes1) do
            [
              { role_id: agent_data_role1.id, workspace_id: client2.display_id }
            ]
          end
          let(:agent) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes1 }) }
          # New client created, new agent with access to another client is created
          let(:params) do
            ticket_params_hash.tap do |hash|
              hash[:workspace_id] = client.display_id
              hash[:responder_id] = agent.id
              hash[:type] = 'Incident'
              hash[:group_id] = nil
            end
          end

          before(:each) do
            allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          end

          it 'should not create the ticket and return the appropriate error' do
            post :create, construct_params({}, params)
            expect(response).to have_http_status(:bad_request)
            expect(parse_response(response.body)['errors'].first['message']).to include("User does not have access to the workspace ID - #{client.display_id}")
          end
        end
      end
    end

    context 'invalid field values' do

      it 'invalid group id' do
        params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>')
        params[:group_id] = @account.groups.ids.sort.last + 1
        before_count = @account.tickets.count
        post :create, construct_params({}, params)
        expect(@account.tickets.count).to eql(before_count)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      # it 'esm account - invalid workspace id' do
      #   enable_esm
      #   params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>')
      #   params[:workspace_id] = 10000
      #   before_count = @account.tickets.count
      #   post :create, construct_params({}, params)
      #   expect(@account.tickets.count).to eql(before_count)
      #   expect(response).to have_http_status(400)
      # ensure
      #
      # end

      # it 'esm account - invalid workspace datatype' do
      #   enable_esm
      #   params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>')
      #   params[:workspace_id] = 'String'
      #   before_count = @account.tickets.count
      #   post :create, construct_params({}, params)
      #   expect(@account.tickets.count).to eql(before_count)
      #   expect(response).to have_http_status(400)
      # ensure
      #
      # end

      # it 'esm account - incorrect workspace id' do
      #   enable_esm
      #   params = ticket_params_hash.merge(custom_fields: {}, description: '<b>test</b>')
      #   params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      #   before_count = @account.tickets.count
      #   post :create, construct_params({}, params)
      #   expect(@account.tickets.count).to eql(before_count)
      #   expect(response).to have_http_status(400)
      # ensure
      #   #Workspace.reset_current
      #
      # end
    end

    context 'br_exclusion' do
      before_all do
        # Setup date only field
        Workspace.primary_workspace.make_current
        @date_only_field = create_custom_field('test_tkt_custom_dateonly_field', 'date', { date_only: true })
        @date_only_field.required_for_closure = true
        @date_only_field.save
        @account.tickets.reload.destroy_all
        @account.reload
      end

      before(:each) do
        stub_private_api
      end

      context 'date only field filled with valid_after_ui_br_exclusion' do

        it 'create ticket when valid_after_ui_br_exclusion is false' do
          error_msg = "{\"message\":\"We're sorry, but something went wrong.\"}"
          allow(controller).to receive(:valid_after_ui_br_exclusion?).and_return(false)
          allow(controller).to receive(:render_base_error).and_return(error_msg)
          params = { description: 'Details about the issue...',
            subject: 'Support Needed...',
            email: 'tom@outerspace.com',
            priority: 1,
            status: 2,
            cc_emails: ['tom@outerspace.com'] }
          post :create, construct_params(params)
          assert_response 204
        end

        it 'create ticket when valid_after_ui_br_exclusion is true' do
          params = { description: 'Details about the issue...',
            subject: 'Support Needed...',
            email: 'tom@outerspace.com',
            priority: 1,
            status: 2,
            cc_emails: ['tom@outerspace.com'] }
          post :create, construct_params(params)
          assert_response 201
        end

        it 'should not call itil_ticket_changes' do
          allow(controller).to receive(:valid_after_ui_br_exclusion?).and_return(true)
          allow(controller).to receive(:delegator_validation).and_return(true)
          expect(controller).not_to receive(:itil_ticket_changes)
          params = { description: 'Details about the issue...',
              subject: 'Support Needed...',
              email: 'tom@outerspace.com',
              priority: 1,
              status: 2,
              cc_emails: ['tom@outerspace.com'] }
          post :create, construct_params(params)
          assert_response 201
        end

        it 'should fail to create ticket when invalid email' do
          allow_any_instance_of(Helpdesk::Ticket).to receive(:create_requester).and_return(nil)
          expect(controller).to receive(:construct_closure_rules_error).and_return('invalid_closure_rules')
          params = { description: 'Details about the issue...',
              subject: 'Support Needed...',
              email: 'dumma@outerspace1.com',
              priority: 1,
              status: 2,
              cc_emails: ['tom@outerspace.com'] }
          post :create, construct_params(params)
          expect(response.status).to eq(400)
          expect(JSON.parse(response.body)).to eq({ 'description' => 'Validation failed', 'errors' => [{'field' => 'base', 'message' => 'Requester should have a valid email address', 'code' => 'invalid_value'}, { 'field' => 'closure_rules', 'message' => 'invalid_closure_rules', 'code' => 'invalid_value' }]})
        end

        it 'should pass by creating requester to create ticket when invalid email' do
          params = { description: 'Details about the issue...',
                     subject: 'Support Needed...',
                     email: 'dumma@outerspace1.com',
                     priority: 1,
                     status: 2,
                     cc_emails: ['tom@outerspace.com'] }
          post :create, construct_params(params)
          expect(response.status).to eq(201)
          expect(JSON.parse(response.body)['ticket']['id']).to be_present
        end

        it 'should not construct closure rules error' do
          allow(controller).to receive(:ember_source?).and_return(true)
          allow_any_instance_of(Helpdesk::Ticket).to receive(:create_requester).and_return(nil)
          params = { description: 'Details about the issue...',
              subject: 'Support Needed...',
              email: 'dumma@outerspace1.com',
              priority: 1,
              status: 2,
              cc_emails: ['tom@outerspace.com'] }
          post :create, construct_params(params)
          expect(response.status).to eq(400)
          expect(JSON.parse(response.body)).to eq({ 'description' => 'Validation failed', 'errors' => [{ 'field' => 'base', 'message' => 'Requester should have a valid email address', 'code' => 'invalid_value' }]})
        end
      end

      context 'dropdown field with br exclusion' do
        it 'non mandate custom dropdown field' do
          ticket = create_ticket
          field1 = create_custom_field_dropdown('test_custom_dropdown', %w[A B C])
          field1.save
          create_business_rule(rule_data: { 'action_data': { 'action': [{ "name": ['test_custom_dropdown_1'], 'property': 'unmandate' }] }, 'condition_data': { 'all': nil } })
          allow_any_instance_of(Account).to receive(:er_wf_dec_2025_bug_fixes?).and_return(true)
          put :update, construct_params({ id: ticket.display_id }, { custom_fields: { test_custom_dropdown: 'junk'} })
          result = JSON.parse(response.body)
          expect(response.code.to_i).to eq(400)
          expect(result['errors'][0]['field']).to eq('test_custom_dropdown')
          expect(result['errors'][0]['code']).to eq('invalid_value')
        ensure
          field1.destroy
          ticket.destroy
        end

        it 'error skipping should not be performed if field it field is not part of exclude_list_from_br' do
          ticket = create_ticket
          field1 = create_custom_field_dropdown('test_custom_dropdown', %w[A B C])
          field1.save
          create_business_rule(rule_data: { 'action_data': { 'action': [{ "name": ['test_custom_dropdown_1'], 'property': 'unmandate' }] }, 'condition_data': { 'all': nil } })

          # mock Ticket::TicketDelegator's error_options and errors.
          allow_any_instance_of(Account).to receive(:er_wf_dec_2025_bug_fixes?).and_return(true)
          allow_any_instance_of(Ticket::TicketDelegator).to receive(:error_options).and_return({'test_custom_dropdown_1' => {}, 'test_custom_dropdown2' => {}})
          allow_any_instance_of(Ticket::TicketsController).to receive(:br_unmandate_list).and_return(%w[test_custom_dropdown_1])
          errors = ActiveModel::Errors.new(ticket)
          errors.add(:test_custom_dropdown, :not_included, list: 'A,B,C')
          allow_any_instance_of(Ticket::TicketDelegator).to receive(:errors).and_return(errors)
          allow_any_instance_of(Ticket::TicketDelegator).to receive(:valid?).and_return(false)

          put :update, construct_params({ id: ticket.display_id }, { custom_fields: { test_custom_dropdown: 'junk' } })
          result = JSON.parse(response.body)
          expect(response.code.to_i).to eq(400)
          expect(result['errors'][0]['field']).to eq('test_custom_dropdown')
          expect(result['errors'][0]['code']).to eq('invalid_value')
        ensure
          field1.destroy
          ticket.destroy
        end
      end
    end
  end

  describe '#update' do
    context 'v2 API' do
      before { stub_public_api }

      context 'when account mode is MSP', account_mode: :msp do
        context 'when workspace_id does not have email domain restriction' do
          let(:new_ws) { create_workspace }
          let(:ticket) { create_ticket(workspace_id: new_ws.display_id) }
          let(:requester) { add_new_user(@account, workspace_id: new_ws.display_id) }

          it 'should update a ticket successfully' do
            params = { requester_id: requester.id, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put :update, construct_params({ id: ticket.display_id }, params)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket']['priority']).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
            expect(parsed_response['ticket']['requester_id']).to eq(requester.id)
          end
        end
      end
    end

    context 'updates service request', account_mode: :msp do
      let(:email_domain_for_new_client) { Faker::Internet.domain_name }
      let(:random_email_domain) { Faker::Internet.domain_name }
      let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
      let(:new_client) { create_client(state: Workspace::WORKSPACE_STATE[:active], email_domains: [email_domain_for_new_client]) }
      let(:client_user) { add_new_user(@account, { workspace_id: client.display_id }) }
      let(:service_request) { create_service_request(workspace_id: client.display_id, requester_id: client_user.id) }
      let(:params) { { description: 'test' } }

      before do
        stub_private_api
        client
        new_client
      end

      after do
        stub_public_api
      end

      context 'updaing the email' do
        context 'new email is passed' do
          context 'when email domain is not restricted in any client', testId: %w(61780352 61780366) do
            let(:params) { { description: 'test', email: "test@#{random_email_domain}", workspace_id: client.display_id } }
            it 'should create new user and update the service request successfully' do
              put :update, construct_params({ id: service_request }, params)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['ticket']['requester_id']).to be_present
              expect(parsed_response['ticket']['requester_id']).to eq(User.find_by(email: "test@#{random_email_domain}").id)
            end
          end

          context 'when email domain is restricted in another client', testId: %w(61780371) do
            let(:params) { { description: 'test', email: "test@#{email_domain_for_new_client}" } }
            it 'should raise validation error' do
              put :update, construct_params({ id: service_request }, params)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq('This email domain is already mapped to another client. Check the email address and try again')
            end
          end
        end

        context 'when email is passed is existing user email' do
          context 'when user is part of same client', testId: %w(61780351 61780365) do
            let(:user) { add_new_user(@account, { workspace_id: client.display_id }) }
            let(:params) { { description: 'test', email: user.email } }
            it 'should update the service request successfully' do
              put :update, construct_params({ id: service_request }, params)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['ticket']['requester_id']).to eq(user.id)
            end
          end

          context 'when user is part of different client', testId: %w(61780355 61780369) do
            let(:user) { add_new_user(@account, { workspace_id: new_client.display_id }) }
            let(:params) { { description: 'test', email: user.email } }
            it 'should raise validation error' do
              put :update, construct_params({ id: service_request }, params)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq('This contact is already mapped to another client. Check the email address and try again')
            end
          end

          context 'when user passed is agent email' do
            let(:params) { { description: 'test', email: @agent.email, workspace_id: client.display_id } }
            it 'should raise validation error' do
              put :update, construct_params({ id: service_request }, params)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq('This contact is already mapped to another client. Check the email address and try again')
            end
          end
        end
      end

      context 'updating requested_for' do
        context 'when new requested_for email is passed' do
          context 'when requested_for domain is not restricted in any client', testId: %w(61780354 61780368) do
            let(:params) { { description: 'test', requested_for_email: "test@#{random_email_domain}" } }
            it 'should create new user and update the service request successfully' do
              put :update, construct_params({ id: service_request }, params)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['ticket']['requested_for_id']).to be_present
              expect(parsed_response['ticket']['requested_for_id']).to eq(User.find_by(email: "test@#{random_email_domain}").id)
            end
          end

          context 'when requested_for domain is restricted in another client', testId: %w(61780372) do
            let(:params) { { description: 'test', requested_for_email: "test@#{email_domain_for_new_client}" } }
            it 'should raise validation error' do
              put :update, construct_params({ id: service_request }, params)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq('This email domain is already mapped to another client. Check the email address and try again')
            end
          end
        end

        context 'when requested_for is passed is existing user email' do
          context 'when user is part of same client', testId: %w(61780353 61780367) do
            let(:user) { add_new_user(@account, { workspace_id: client.display_id }) }
            let(:params) { { description: 'test', requested_for_email: user.email } }
            it 'should update the service request successfully' do
              put :update, construct_params({ id: service_request }, params)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['ticket']['requested_for_id']).to eq(user.id)
            end
          end

          context 'when user is part of different client', testId: %w(61780356 61780370) do
            let(:user) { add_new_user(@account, { workspace_id: new_client.display_id }) }
            let(:params) { { description: 'test', requested_for_email: user.email } }
            it 'should raise validation error' do
              put :update, construct_params({ id: service_request }, params)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq('This contact is already mapped to another client. Check the email address and try again')
            end
          end

          context 'when user passed is agent email' do
            let(:params) { { description: 'test', requested_for_email: @agent.email, workspace_id: client.display_id } }
            it 'should raise validation error' do
              put :update, construct_params({ id: service_request }, params)
              expect(response).to have_http_status(:bad_request)
              expect(parsed_response['errors'].first['message']).to eq('This contact is already mapped to another client. Check the email address and try again')
            end
          end
        end
      end

      context 'updating requester_id' do
        context 'when requester_id of same client is given' do
          let(:user) { add_new_user(@account, { workspace_id: client.display_id }) }
          let(:params) { { description: 'test', requester_id: user.id } }
          it 'should update the service request successfully' do
            put :update, construct_params({ id: service_request }, params)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket']['requester_id']).to eq(user.id)
          end
        end

        context 'when requester_id of another client is given' do
          let(:user) { add_new_user(@account, { workspace_id: new_client.display_id }) }
          let(:params) { { description: 'test', requester_id: user.id } }
          it 'should raise validation error' do
            put :update, construct_params({ id: service_request }, params)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors'].first['message']).to eq('The given contact is not associated with the client')
          end
        end

        context 'when requester_id is passed is agent' do
          let(:params) { { description: 'test', requester_id: @agent.id, workspace_id: client.display_id } }
          it 'should raise validation error' do
            put :update, construct_params({ id: service_request }, params)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors'].first['message']).to eq('The given requester is not associated with the client')
          end
        end
      end

      context 'updating requested_for_id' do
        context 'when requested_for_id of same client is given' do
          let(:user) { add_new_user(@account, { workspace_id: client.display_id }) }
          let(:params) { { description: 'test', requested_for_id: user.id } }
          it 'should update the service request successfully' do
            put :update, construct_params({ id: service_request }, params)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket']['requested_for_id']).to eq(user.id)
          end
        end

        context 'when requested_for_id of another client is given' do
          let(:user) { add_new_user(@account, { workspace_id: new_client.display_id }) }
          let(:params) { { description: 'test', requested_for_id: user.id } }
          it 'should raise validation error' do
            put :update, construct_params({ id: service_request }, params)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors'].first['message']).to eq('This contact is already mapped to another client. Check the email address and try again')
          end
        end

        context 'when requested_for_id is passed is agent' do
          let(:params) { { description: 'test', requested_for_id: @agent.id } }
          it 'should update the service request successfully' do
            put :update, construct_params({ id: service_request }, params)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket']['requested_for_id']).to eq(@agent.id)
          end
        end
      end
    end
  end

  describe '#properties' do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      it 'update properties with due_by for unresolved ticket' do
        test_tkt = create_ticket({ status: 1 })
        due_by = 15.days.since
        put :properties, construct_params({id: test_tkt.display_id}, { due_by: due_by.iso8601 })
        assert_response 200
        result = JSON.parse(response.body)
        expect(result['ticket']['due_by'].to_time.utc.to_date).to eql(due_by.utc.to_date)
      ensure
        test_tkt&.destroy
      end
    end
  end

  it 'Should have false values in observer data if a custom checkbox is unselected' do
    User.current = @agent
    allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(true)
    cus_tkt_field = create_custom_field('custom_checkbox_1', 'checkbox')
    cus_tkt_field.update(prefered_ff_col: 'gf_boolean_01')
    ticket = create_ticket
    ticket.additional_data['gf_boolean_01'] = true
    ticket.save
    expect(ticket.instance_variable_get(:@model_changes)[:additional_data_changes]['gf_boolean_01']).to eq([false, true])
    ticket.additional_data['gf_boolean_01'] = nil
    ticket.save
    expect(ticket.instance_variable_get(:@model_changes)[:additional_data_changes]['gf_boolean_01']).to eq([true, nil])
    expect(ticket.instance_variable_get(:@observer_changes)['gf_boolean_01'.to_sym]).to eq([true, false])
  end

  describe 'requested item attachments' do

    before(:each) { allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true) }

    describe '#attachment_list' do
      let(:ticket) { create_ticket }

      it 'uses correct includes based on feature flag' do
        allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true)
        get :attachment_list, controller_params({ id: ticket.display_id, attachable_type: 'Catalog::RequestedDocument' })
        expect(response).to be_successful

        allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false)
        get :attachment_list, controller_params({ id: ticket.display_id, attachable_type: 'Helpdesk::Note' })
        expect(response).to be_successful
      end
    end

    context 'mobile cases' do

      before(:each) { allow(controller).to receive(:is_native_mobile?).and_return(true) }

      it 'should return requested item attachment in ticket - old version' do
        stub_private_api
        ticket_id = create_service_request
        sample_ticket = @account.tickets.find_by(display_id: ticket_id)
        sample_ticket.requested_catalog_items.first.attachments << build_attachment
        sample_ticket.save!
        get :show, controller_params({ id: ticket_id })
        result = JSON.parse(response.body)
        expect(result['ticket']['attachments']).to be_present
      end

      it 'should not return requested item attachment in ticket - new version' do
        stub_private_api
        ticket_id = create_service_request
        sample_ticket = @account.tickets.find_by(display_id: ticket_id)
        sample_ticket.requested_catalog_items.first.attachments << build_attachment
        sample_ticket.save!
        get :show, controller_params({ id: ticket_id, include: 'ticket_attachments' })
        result = JSON.parse(response.body)
        expect(result['ticket']['attachments']).to be_empty
      end
    end
  end

  describe '#export' do
    before(:each) do
      stub_private_api
    end

    let(:params) do
      {
        format: 'csv',
        date_filter: 30,
        export_fields: {
          subject: 'Subject',
          status_name: 'Status',
          priority_name: 'Priority',
          group_name: 'Agent Group',
          responder_name: 'Agent',
          requester_location_name: 'Contact Location',
          requester_vip: 'VIP Contact',
          workspace_state: 'Client Status',
          display_id: 'Ticket Id',
          requester_name: 'Contact Name',
          requester_info: 'Contact Email'
        },
        custom_fields: {},
        data_hash: [
          {
            condition: 'created_at',
            operator: 'is_greater_than',
            value: 'six_months',
            type: 'default'
          }
        ],
        ticket_state_filter: 'created_at',
        selected_filter_view: {
          id: 'all_tickets',
          name: 'All Tickets',
          is_additional_filters_applied: false
        },
        workspace_id: nil,
        advanced_data_hash: nil,
        start_date: '2024-09-25',
        end_date: '2025-03-25'
      }
    end

    let(:workspace_form) { instance_double('WorkspaceForm', id: 1) }

    before do
      @user = User.first.make_current
      create_ticket({workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID})
      allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
      allow(account).to receive(:workspace_form_from_cache).and_return(workspace_form)
      allow(workspace_form).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: [], flat_fields: [])
      allow(controller).to receive(:validate_export_params).and_return(true)
      allow(controller).to receive(:validate_export_privilege).and_return(true)
    end

    context 'when account mode is msp', account_mode: :msp do
      context 'when msp_ticket flag is true' do
        it 'enqueues the export job and returns a 202 status' do
          msp_client = create_msp_client
          Sidekiq::Testing.inline! do
            post :export, params: { ticket: params, start_date: params[:start_date], end_date: params[:end_date] }, format: :json
          end
          expect(response.status).to eq(202)
          expect(response.body).to include('success')
        end

        it 'enqueues the export job and returns a 202 even the user not associated with any client' do
          allow_any_instance_of(User).to receive(:member_workspaces).and_return([])
          msp_client = create_msp_client
          Sidekiq::Testing.inline! do
            post :export, params: { ticket: params, start_date: params[:start_date], end_date: params[:end_date] }, format: :json
          end
          expect(response.status).to eq(202)
          expect(response.body).to include('success')
        end

        it 'enqueues the export job and returns a 202 when the portal is nil' do
          msp_client = create_msp_client
          allow(msp_client).to receive(:portal).and_return(nil)
          allow(User.current).to receive(:member_workspaces).and_return([msp_client])
          Sidekiq::Testing.inline! do
            post :export, params: { ticket: params, start_date: params[:start_date], end_date: params[:end_date] }, format: :json
          end
          expect(response.status).to eq(202)
          expect(response.body).to include('success')
        end

        it 'enqueues the export job and returns a 202 when the host is nil' do
          msp_client = create_msp_client
          portal_double = instance_double('Portal', host: nil)
          allow(msp_client).to receive(:portal).and_return(portal_double)
          allow(User.current).to receive(:member_workspaces).and_return([msp_client])
          Sidekiq::Testing.inline! do
            post :export, params: { ticket: params, start_date: params[:start_date], end_date: params[:end_date] }, format: :json
          end
          expect(response.status).to eq(202)
          expect(response.body).to include('success')
        end

        it 'should pass by creating requester to create ticket when invalid email with msp mode' do
          params = { description: 'Details about the issue...',
                     subject: 'Support Needed...',
                     email: 'dumma@outerspace1.com',
                     priority: 1,
                     status: 2,
                     cc_emails: ['tom@outerspace.com'] }
          post :create, construct_params(params)
          expect(response.status).to eq(201)
          expect(JSON.parse(response.body)['ticket']['id']).to be_present
        end
      end
    end

    context 'when account mode is itsm' do
      it 'enqueues the export job and returns a 202 status' do
        params = { format: 'csv', date_filter: 30, export_fields: { subject: 'Subject', status_name: 'Status', requester_name: 'Contact Name' },
          custom_fields: {}, data_hash: [{ condition: 'created_at', operator: 'is_greater_than', value: 'six_months', type: 'default' }],
          ticket_state_filter: 'created_at', selected_filter_view: { id: 'all_tickets', name: 'All Tickets', is_additional_filters_applied: false },
          workspace_id: nil, advanced_data_hash: nil, start_date: '2024-09-25', end_date: '2025-03-25' }
        Sidekiq::Testing.inline! do
          post :export, params: { ticket: params, start_date: params[:start_date], end_date: params[:end_date] }, format: :json
        end
        expect(response.status).to eq(202)
        expect(response.body).to include('success')
      end
    end
  end

  describe '#workspace_state' do
    context 'when workspace state is Inactive' do
      let(:ticket) { create_ticket({workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}) }

      it 'returns the translated deactivated text' do
        Account.current.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).update!(state: Workspace::WORKSPACE_STATE[:inactive])
        expect(ticket.workspace_state).to eq(I18n.t('agent.deactivated'))
      end
    end

    context 'when workspace state is Active' do
      let(:ticket) { create_ticket({workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}) }

      it 'returns the capitalized state name' do
        Account.current.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).update!(state: Workspace::WORKSPACE_STATE[:active])
        expect(ticket.workspace_state).to eq('Active')
      end
    end
  end

  describe '#csv_headers' do
    let(:workspace_state_field) { { label: 'Client Status', value: 'workspace_state', selected: true } }

    context 'when account mode is MSP and headers is returned', account_mode: :msp do
      it 'includes the workspace_state_field in the result' do
        headers = Ticket::TicketModelExtension.csv_headers
        expect(headers.any? { |h| h[:value] == 'workspace_state' }).to be_truthy
      end
    end

    context 'when account mode is ITSM and headers is returned' do
      it 'should not includes the workspace_state_field in the result' do
        headers = Ticket::TicketModelExtension.csv_headers
        expect(headers.any? { |h| h[:value] == 'workspace_state' }).to be_falsey
      end
    end

    context 'when agent skills are configured' do
      before do
        allow(Account.current).to receive(:agent_skills_configured?).and_return(true)
      end

      it 'includes the skill field in the result' do
        headers = Ticket::TicketModelExtension.csv_headers
        skill_header = headers.find { |h| h[:value] == 'skill_name' }
        expect(skill_header).not_to be_nil
        expect(skill_header[:label]).to eq('Skill')
        expect(skill_header[:selected]).to be_falsey
      end
    end

    context 'when agent skills are not configured' do
      before do
        allow(Account.current).to receive(:agent_skills_configured?).and_return(false)
      end

      it 'does not include the skill field in the result' do
        headers = Ticket::TicketModelExtension.csv_headers
        skill_header = headers.find { |h| h[:value] == 'skill_name' }
        expect(skill_header).to be_nil
      end
    end
  end

  describe '#filter' do
    context 'when query contains workspace_id' do
      let(:display_id) { Faker::Number.number(digits: 2) }
      before(:each) do
        stub_private_api
        @workspace = create_workspace(@account)
        allow(Account.current).to receive(:workspaces_from_cache_by_display_ids).and_return({@workspace.display_id => @workspace})
        allow(controller).to receive(:current_context).and_return(@workspace)
        RequestStore.store[:tickets_filter_workspace] = nil
      end

      it 'extracts workspace_id from query and sets it in RequestStore' do
        query = "(status:2 OR status:3 OR status:4 OR status:5) AND workspace_id: #{@workspace.display_id}"
        get :filter, params: { query: query.to_json }

        expect(RequestStore.store[:tickets_filter_workspace]).to eq(@workspace)
        expect(controller.params[:workspace_id].to_i).to eq(@workspace.display_id)
      end

      it 'sets Workspace.global_workspace when workspace_id is WORKSPACE_DISPLAY_ID_ZERO' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        allow(Workspace).to receive(:global_workspace).and_return(double('Workspace', display_id: display_id))
        query = "(status:2) AND workspace_id:#{Workspace::WORKSPACE_DISPLAY_ID_ZERO}"
        get :filter, params: { query: query.to_json }
        expect(RequestStore.store[:tickets_filter_workspace].display_id).to eq(display_id)
        expect(controller.params[:workspace_id].to_i).to eq(display_id)
      end

      it 'sets Workspace.global_workspace when workspace_id is GLOBAL_WORKSPACE_DISPLAY_ID' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        allow(Workspace).to receive(:global_workspace).and_return(double('Workspace', display_id: display_id))
        query = "(status:2) AND workspace_id:#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}"
        get :filter, params: { query: query.to_json }
        expect(RequestStore.store[:tickets_filter_workspace].display_id).to eq(display_id)
        expect(controller.params[:workspace_id].to_i).to eq(display_id)
      end
    end

    context 'when query contains workspace_id as 0' do
      it 'extracts workspace_id from query and sets it in RequestStore' do
        query = "(status:2 OR status:3 OR status:4 OR status:5) AND workspace_id: #{Workspace::WORKSPACE_DISPLAY_ID_ZERO}"
        get :filter, params: { query: query.to_json }

        expect(controller.params[:workspace_id].to_i).to eq(Workspace::WORKSPACE_DISPLAY_ID_ZERO)
      end
    end

    context 'when workspace_id is 0 (show tickets from all other workspaces)' do
      it 'sets global workspace in RequestStore' do
        global_ws = Workspace.global_workspace
        allow(controller).to receive(:current_context).and_return(global_ws)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        query = "(status:2) AND workspace_id: #{Workspace::WORKSPACE_DISPLAY_ID_ZERO}"
        get :filter, params: { query: query.to_json }

        expect(RequestStore.store[:tickets_filter_workspace].display_id).to eq(global_ws.display_id)
        expect(controller.params[:workspace_id].to_i).to eq(global_ws.display_id)
      end
    end
  end

  context 'dex_asset_name field' do
    it 'should craete a ticket with dex_asset_name' do
      params = { description: 'Details about the issue...',
                subject: 'Support Needed...',
                email: 'tom@outerspace.com',
                priority: 1,
                status: 2,
                dex_asset_name: 'Test Asset' }
      post :create, construct_params(params)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should return dex_asset_name in the ticket show response if show_dex_fields is true' do
      test_tkt = create_ticket({dex_asset_name: 'Test Asset'})
      get :show, controller_params({ id: test_tkt.display_id, show_dex_fields: true })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      result = JSON.parse(response.body)
      expect(result['ticket']['dex_asset_name']).to eq('Test Asset')
    end

    it 'should not return dex_asset_name in the ticket show response if show_dex_fields is false' do
      test_tkt = create_ticket({dex_asset_name: 'Test Asset'})
      get :show, controller_params({ id: test_tkt.display_id, show_dex_fields: false })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      result = JSON.parse(response.body)
      expect(result['ticket']['dex_asset_name']).to be_nil
    end

    it 'should not return dex_asset_name in the ticket show response if show_dex_fields is not provided' do
      test_tkt = create_ticket({dex_asset_name: 'Test Asset'})
      get :show, controller_params({ id: test_tkt.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      result = JSON.parse(response.body)
      expect(result['ticket']['dex_asset_name']).to be_nil
    end
  end

  describe 'GET #show' do
    let(:test_ticket) { create_ticket(ticket_params_hash) }

    before do
      @account.technicians.first.make_current
      mock_admin_user
    end

    context 'when current_user has copilot abilities role' do
      before do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
        allow(controller).to receive(:log_copilot_metrics)
      end

      it 'should call log_copilot_metrics with eligible_ticket event' do
        get :show, controller_params(id: test_ticket.display_id)
        expect(controller).to have_received(:log_copilot_metrics).with(
          event_type: 'eligible_ticket',
          context_type: 'similar_incident_suggester',
          ticket_ids: test_ticket.display_id.to_s
        )
      end
    end

    context 'when current_user does not has copilot abilities role' do
      before do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)
      end

      it 'does not send virtual agent metrics' do
        get :show, controller_params({ id: test_ticket.display_id })
        expect(response).to have_http_status(:ok)
      end
    end

    context 'with similar_ticket_meta include parameter' do
      before do
        stub_private_api
      end

      after do
        stub_public_api
      end

      context 'when similar_ticket_suggester is enabled' do
        before do
          Account.current.enable_mee_sts_improvements!
          allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(true)
        end

        it 'includes meta with similar_ticket_meta when include param is present' do
          cached_ticket_ids = [100, test_ticket.display_id, 300]
          service = Ticket::ResolvedSimilarTicketsService.new(ticket: test_ticket)
          service.cache_resolved_ticket_ids(cached_ticket_ids)

          get :show, controller_params({ id: test_ticket.display_id, include: 'similar_ticket_meta' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash).to have_key('meta')
          expect(response_hash['meta']).to have_key('similar_tickets')
          expect(response_hash['meta']['similar_tickets']).to have_key('previous_id')
          expect(response_hash['meta']['similar_tickets']).to have_key('next_id')
        ensure
          redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:resolved_similar_ticket_ids] % {
            account_id: @account.id,
            user_id: User.current.id
          }
          BaseRedis.remove_key(redis_key)
        end

        it 'returns correct previous and next IDs from cached list' do
          cached_ticket_ids = [100, test_ticket.display_id, 300]
          service = Ticket::ResolvedSimilarTicketsService.new(ticket: test_ticket)
          service.cache_resolved_ticket_ids(cached_ticket_ids)

          get :show, controller_params({ id: test_ticket.display_id, include: 'similar_ticket_meta' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash['meta']['similar_tickets']['previous_id']).to eq(100)
          expect(response_hash['meta']['similar_tickets']['next_id']).to eq(300)
        ensure
          redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:resolved_similar_ticket_ids] % {
            account_id: @account.id,
            user_id: User.current.id
          }
          BaseRedis.remove_key(redis_key)
        end

        it 'does not include meta when similar_ticket_meta is not in include params' do
          get :show, controller_params({ id: test_ticket.display_id })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash).not_to have_key('meta')
        end
      end

      context 'when similar_ticket_suggester is disabled' do
        before do
          Account.current.enable_mee_sts_improvements!
          allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(false)
        end

        it 'does not include meta even when similar_ticket_meta is in include params' do
          get :show, controller_params({ id: test_ticket.display_id, include: 'similar_ticket_meta' })
          expect(response).to have_http_status(:ok)
          response_hash = JSON.parse(response.body)
          expect(response_hash).not_to have_key('meta')
        end
      end
    end
  end

  private

  def create_msp_client
    msp_client = Client.msp_client || Client.create!({ name: Faker::Name.name, state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, template_type: Workspace::TEMPLATE_TYPE[:it], primary: false, display_id: Client::MSP_CLIENT_DISPLAY_ID, workspace_strategy_attributes: { strategy_type: WorkspaceStrategy.strategy_types[:client], meta_data: {}, location_attributes: { name: Faker::Name.name } } })
    unless msp_client.portal
      msp_client_portal = Portal.create!({ name: Faker::Name.name, account_id: @account.id, portal_url: "#{Faker::Internet.domain_name}.com" })
      WorkspaceSharedSetting.create!({account: @account, workspace: msp_client, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: msp_client_portal.id, created_by: @account.users.last.email})
    end
    msp_client
  end

  def create_business_rule(option_params = {})
    Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    @business_rule = Account.current.business_rules.new(
      name: Faker::Lorem.words(number: 10).join(' '),
      description: Faker::Lorem.paragraph,
      module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
      user_type: BusinessRules::Constants::USER_TYPE[:agent],
      form_type: option_params[:form_type] || 3,
      rule_data: option_params[:rule_data] || {action_data: {action: [{name: %w(responder_id group_id), property: 'mandate'}]}, condition_data: {all: nil}},
      state: 3,
      flags: option_params[:flag] || 13,
      rule_type: option_params[:rule_type] || 3,
      workspace_id: option_params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    )
    @business_rule.position = 1
    @business_rule.save
    @business_rule
  end

  def mock_admin_user
    allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
    allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
  end

  def tickets(count)
    tickets = []
    count.times do
      tickets << create_ticket(ticket_params_hash)
    end
    tickets
  end

  def ws_ticket_params_hash(options: {})
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params_hash = { email: email, description: description, subject: subject,
                    priority: 2, status: 2, type: options[:type] || 'Incident', responder_id: @agent.id, source: 1,
                    due_by: 14.days.since.iso8601, workspace_id: options[:workspace_id], fr_due_by: 1.day.since.iso8601, custom_fields: {} }
    params_hash
  end

  def ticket_params_hash(options: {})
    # cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    tags = [Faker::Name.name, Faker::Name.name]
    @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
    params_hash = { email: email, description: description, subject: subject,
                      priority: 2, status: 2, type: options[:type] || 'Incident', responder_id: @agent.id, source: 1, tags: tags,
                      due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601, group_id: @create_group.id, custom_fields: {} }
    params_hash
  end

  def update_ticket_params_hash(ticket_type = 'Incident')
    agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    @update_group ||= create_group_with_agents(@account, agent_list: [agent.id])
    params_hash = { description: description, subject: subject, priority: 4, status: 2, type: ticket_type,
                    responder_id: agent.id, source: 3, tags: %w[update_tag1 update_tag2],
                    due_by: 12.days.since.iso8601, fr_due_by: 4.days.since.iso8601, group_id: @update_group.id }
    params_hash
  end

  def fetch_ticket
    ticket = Account.current.tickets.where('source != ?', 10).last || create_ticket(ticket_params_hash)
    ticket
  end

  def enable_esm
    @account.technicians.first.make_current
  end

  def give_access_for_workspaces
    allow_any_instance_of(Ticket::TicketsController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(Ticket::TicketsController).to receive(:check_user_workspace).and_return(true)
    allow_any_instance_of(Ticket::TicketsController).to receive(:accessible_workspace).and_return(true)
  end

  def destroy_business_rule
    @business_rule.destroy if @business_rule
    Account.current.features.business_rules.destroy if Account.current.business_rules_enabled?
  end

  def create_closure_rules
    @closure_rules = FactoryBot.build(:config,
      account_id: @account.id,
      config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved: []}, service_request: {closed: [], resolved: []}}},
      config_type: ::Config::TYPES[:closure_rules_ticket],
      created_at: Time.zone.now.to_f,
      updated_at: Time.zone.now.to_f)
    @closure_rules.save
  end

  def destroy_closure_rules
    @closure_rules.destroy if @closure_rules
  end

  def ticket_mapping_setup
    Account.current.flexifield_def_entries.destroy_all
    ticket_one = create_ticket({workspace_id: primary_workspace.display_id})
    ticket_two = create_ticket({workspace_id: primary_workspace.display_id})
    ticket_three = create_ticket({workspace_id: primary_workspace.display_id})
    TicketMappings.create(predecessor_ticket_id: ticket_one.id, successor_ticket_id: ticket_two.id, account_id: @account.id)
    TicketMappings.create(predecessor_ticket_id: ticket_two.id, successor_ticket_id: ticket_three.id, account_id: @account.id)
    return [ticket_one, ticket_two, ticket_three]
  end

  def enable_move_ws_checks

    give_access_for_workspaces
    @agent.user_roles.each do |user_role|
      RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace.primary_workspace_display_id}).call
    end
    @agent.workspace_privileges.create({ workspace_id: Workspace.primary_workspace_display_id })
  end

  def disable_move_ws_checks

    @agent.workspace_privileges.find_by(workspace_id: Workspace.primary_workspace_display_id).try(:destroy)
  end

  def link_problem(ticket, problem)
    map_itil_records(ticket, problem.id, :problem, :link)
  end

  def get_authorization(scope_value, privilege_list = nil)
    privilege_list = privilege_list || %w(manage_tickets 0 delete_ticket)
    role = create_role( { name: Faker::Name.name, privilege_list: privilege_list})
    role_arr = [{ role_id: role.id, scope: scope_value }]
    restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
    ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
  end

  def assoicate_parent_child_tickets(parent_ticket, child_ticket)
    association = parent_ticket.minor_tickets_association.build(minor_ticket_id: child_ticket.id)
    association.save
  end

  def workspace_setup

    allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
    add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets]})
    Account.current.flexifield_def_entries.destroy_all
  end

  def export_params_constructor
    export_params = { data_hash: [{condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}],
    ticket_state_filter: 'created_at', date_filter: '30', start_date: '', end_date: '', export_fields: { display_id: 'Ticket Id',
    subject: 'Subject', description: 'Description', status_name: 'Status', priority_name: 'Priority', source_name: 'Source',
    ticket_type: 'Type', department_name: 'Department', requester_name: 'Requester Name', requester_info: 'Requester Email', responder_name: 'Agent',
    group_name: 'Group', created_at: 'Created Time', due_by: 'Due by Time', resolved_at: 'Resolved Time', closed_at: 'Closed Time', updated_at: 'Last Updated Time', first_response_time: 'Initial Response Time',
    time_tracked_hours: 'Time Tracked', first_res_time_bhrs: 'First Response Time (in Hrs)', resolution_time_bhrs: 'Resolution Time (in Hrs)', outbound_count: 'Agent interactions', inbound_count: 'Customer interactions',
    resolution_status: 'Resolution Status', first_response_status: 'First Response Status', ticket_tags: 'Tags', ticket_survey_results: 'Survey Result', category: 'Category', sub_category: 'Sub-Category', item_category: 'Item' }, custom_fields: {} }
    export_params
  end

  def scenario_tag_update_model_changes(key, tags, scn_automator, ticket)
    {}.tap do |tag_hash|
      tag_hash[:scenario_executed] = { id: scn_automator.id, name: scn_automator.name }
      tag_hash["tags_#{key}".to_sym] = tags
      tag_hash[:tags] = { key.to_sym => tags }
      tag_hash[:ticket_tags] = [Enrichment::Constant::DONT_CARE_VALUE, ticket.tags.map(&:name)]
    end
  end

  def tag_update_model_changes(key, tags, ticket)
    {}.tap do |tag_hash|
      tag_hash["tags_#{key}".to_sym] = tags
      tag_hash[:tags] = { key.to_sym => tags }
      tag_hash[:ticket_tags] = [Enrichment::Constant::DONT_CARE_VALUE, ticket.tags.map(&:name)]
    end
  end

  class Response
    attr_accessor :body, :status, :response_headers

    def initialize(body)
      @body = body
      @status = 200
      @response_headers = {}
    end
  end
end
