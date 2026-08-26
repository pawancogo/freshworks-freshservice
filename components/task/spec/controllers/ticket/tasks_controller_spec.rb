require_relative("../../spec_helper")
require_relative(Rails.root.join("spec/support/workspaces_helper.rb"))
require_relative(Rails.root.join("spec/support/workspace_helper.rb"))
require Rails.root.join('components/task/spec/helpers/task/business_rule_test_helper.rb')
module Ticket
  RSpec.describe TasksController, type: :controller, v2_controller: true do
    routes { Task::Engine.routes }

    include(::Ticket::TicketTaskTestHelper)
    include(::Ticket::TicketsTestHelper)
    include(::FormFieldTestHelper)
    include(::OlaPoliciesTestHelper)
    include(::WorkspacesHelper)
    include(::WorkspaceHelper)
    include TaskHelper
    include Itil::ItilModuleHelper
    include ControllerTestHelper
    include ClientHelper
    include BusinessRuleHelper
    include Task::BusinessRuleTestHelper
    include ::GroupHelper

    let(:task) { Itil::ItTask.where(taskable_type: 'Helpdesk::Ticket', deleted: false).first || create_task(owner_id: @agent.id, taskable_id: create_ticket.id, taskable_type: 'Helpdesk::Ticket') }

    before_all do
      task_form_setup
    end

    before do
      setup
      @agent.make_current
      @account.itil_tasks.destroy_all
      allow_any_instance_of(Workspace).to(receive(:incident_enabled?).and_return(true))
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:set_priority_matrix).and_return(true))
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:ticket_type_inclusion).and_return(true))
      allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
    end

    before_all do
      RSpec::Mocks.with_temporary_scope do
        task_form_setup
        @account.itil_tasks.destroy_all
        allow_any_instance_of(Workspace).to(receive(:incident_enabled?).and_return(true))
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:set_priority_matrix).and_return(true))
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:ticket_type_inclusion).and_return(true))
        allow_any_instance_of(User).to(receive(:has_ticket_permission?).and_return(true))
        @account.ola_policies.destroy_all
        @account.features.customer_olas.create
        create_custom_fields
      end
    end
    after do

      stub_public_api
    end
    def wrap_cname(params)
      { :task => params }
    end
    def ticket
      create_ticket
    end
    def task
      (Itil::ItTask.where(:taskable_type => "Helpdesk::Ticket", :deleted => false).first or create_ticket_task(:owner_id => @agent.id, :ticket_id => ticket.id))
    end
    def create_task_params(options = {})
      params_hash = { title: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph , status: options[:status] || Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], workspace_id: options[:workspace_id] }
      params_hash
    end
    def update_ticket_task_params
      description = Faker::Lorem.paragraph
      params_hash = { :description => description }
      params_hash
    end
    def workspace_display_id
      @account.workspaces.primary_workspace.display_id
    end
    def workspace_setup
      RSpec::Mocks.with_temporary_scope do

        allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
        add_agent_to_workspace(@agent, :privilege_list => (["manage_tickets"]))
      end
    end
    context do
      before_all do
        workspace_setup
      end
      it 'show action shows workspace id for public API' do
        begin
          stub_public_api
          ticket = create_ticket(workspace_id: workspace_display_id)
          task_obj = create_ticket_task(owner_id: @agent.id, ticket_id: ticket.id, workspace_id: workspace_display_id)
          get(:show, controller_params(id: task_obj.display_id, ticket_id: ticket_display_id(task_obj), type: 'helpdesk_tickets'))
          assert_response(200)
          expect(JSON.parse(response.body)['task'].key?('workspace_id')).to(eq(true))
        ensure
          ticket&.destroy
          task_obj&.destroy
        end
      end

      it 'index action shows workspace id for public API' do
        begin
          stub_public_api
          ticket = create_ticket(workspace_id: workspace_display_id)
          task_obj = create_ticket_task(owner_id: @agent.id, ticket_id: ticket.id, workspace_id: workspace_display_id)
          get(:index, controller_params(ticket_id: ticket_display_id(task_obj), type: 'helpdesk_tickets'))
          assert_response(200)
          tasks = JSON.parse(response.body)['tasks']
          tasks.each { |tsk| expect(tsk.key?('workspace_id')).to(eq(true)) }
        ensure
          ticket&.destroy
          task_obj&.destroy
        end
      end

      it 'creates public API with workspace id' do
        begin
          stub_public_api
          params = create_task_params
          params[:workspace_id] = workspace_display_id
          ticket = create_ticket(workspace_id: workspace_display_id)
          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
          assert_response(201)
          actual_response = parse_response(@response.body)
          expect(workspace_display_id).to(eq(actual_response['task']['workspace_id']))
        ensure
          ticket&.destroy
        end
      end
      it 'update task workspace' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        begin
          stub_public_api
          params = create_task_params
          new_workspace = create_workspaces
          params[:workspace_id] = new_workspace.display_id
          ticket = create_ticket(workspace_id: new_workspace.display_id)
          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
          assert_response(201)
          actual_response = parse_response(@response.body)
          expect(1).to(eq(actual_response['task']['status']))
          expect(params[:title]).to(eq(actual_response['task']['title']))
          expect(new_workspace.display_id).to(eq(actual_response['task']['workspace_id']))
          group = create_group(@account, name: Faker::Lorem.sentence, workspace_id: workspace_display_id)
          group.agent_groups.create(user_id: @agent.id, group_id: group.id)
          params_hash = update_ticket_task_params.merge(workspace_id: workspace_display_id, notify_before: 1800, owner_id: @agent.id, group_id: group.id)
          task_obj = new_workspace.itil_tasks.find_by(title: params[:title])
          actual_ws = Account.current.workspaces.find_by(display_id: workspace_display_id)
          allow_any_instance_of(Workspace).to receive(:groups_from_cache).and_return(actual_ws.groups_from_cache)
          put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash))
          assert_response(200)
          result = parse_response(@response.body)
          expect(params_hash[:description]).to(eq(result['task']['description']))
          expect(1800).to(eq(result['task']['notify_before']))
          expect(workspace_display_id).to(eq(result['task']['workspace_id']))
          expect(@agent.id).to(eq(result['task']['agent_id']))
          expect(group.id).to(eq(result['task']['group_id']))
          task_obj.reload
          match_json(task_public_summary_pattern(task_obj))
        ensure
          task_obj&.destroy
          ticket&.destroy
          group&.agent_groups&.destroy_all
          group&.destroy
          new_workspace&.destroy
        end
      end
      it 'creates a public API task with workspace id and group id' do
        begin
          stub_public_api
          params = create_task_params
          params[:workspace_id] = workspace_display_id
          group = create_group(@account, name: Faker::Lorem.sentence, workspace_id: workspace_display_id)
          params[:group_id] = group.id
          ticket = create_ticket(workspace_id: workspace_display_id)
          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
          assert_response(201)
          actual_response = parse_response(@response.body)
          expect(1).to eq(actual_response['task']['status'])
          expect(params[:title]).to eq(actual_response['task']['title'])
          expect(group.id).to eq(actual_response['task']['group_id'])
          expect(workspace_display_id).to eq(actual_response['task']['workspace_id'])
        ensure
          ticket&.destroy
          group&.destroy
        end
      end
      it 'creates should fail public API group id from different workspace' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        begin
          stub_public_api
          new_workspace = create_workspaces
          params = create_task_params
          params[:workspace_id] = new_workspace.display_id
          group_from_another_workspace = create_group(@account, name: Faker::Lorem.sentence, workspace_id: workspace_display_id)
          params[:group_id] = group_from_another_workspace.id
          ticket = create_ticket(workspace_id: new_workspace.display_id)
          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
          assert_response(400)
          actual_response = parse_response(@response.body)
          expect(actual_response).to(eq(invalid_group_id_response))
        ensure
          ticket&.destroy
          group_from_another_workspace&.destroy
          new_workspace&.destroy
        end
      end

      it 'updates public API with workspace id' do
        begin
          stub_public_api
          ticket = create_ticket(workspace_id: workspace_display_id)
          task_obj = create_ticket_task(owner_id: @agent.id, ticket_id: ticket.id, workspace_id: workspace_display_id)
          new_workspace = create_workspaces
          params_hash = update_ticket_task_params.merge(workspace_id: new_workspace.display_id)
          put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash))
          assert_response(200)
          actual_response = parse_response(@response.body)
          expect(new_workspace.display_id).to(eq(actual_response['task']['workspace_id']))
        ensure
          ticket&.destroy
          task_obj&.destroy
        end
      end

      it("private index with workspace id") do
        begin
          (stub_private_api
          ticket = create_ticket(:workspace_id => workspace_display_id)
          task_obj = create_ticket_task(:owner_id => @agent.id, :ticket_id => ticket.id, :workspace_id => workspace_display_id)
          get(:index, controller_params(:ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets"))
          assert_response(200)
          tasks = JSON.parse(response.body)["tasks"]
          assert_operator(tasks.size, :>, 0)
          tasks.each { |tsk| expect(tsk.key?("workspace_id")).to(eq(true)) })
        ensure
          (ticket&.destroy
          task_obj&.destroy)
        end
      end
      it("private index with workspace single mode") do
        begin
          (allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
          stub_private_api
          ticket = create_ticket(:workspace_id => workspace_display_id)
          task_obj = create_ticket_task(:owner_id => @agent.id, :ticket_id => ticket.id, :workspace_id => workspace_display_id)
          get(:index, controller_params(:ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets"))
          assert_response(200)
          tasks = JSON.parse(response.body)["tasks"]
          assert_operator(tasks.size, :>, 0)
          tasks.each { |tsk| expect(tsk.key?("workspace_id")).to(eq(true)) })
        ensure
          (
          ticket&.destroy
          task_obj&.destroy)
        end
      end

      it("private create with workspace id") do
        begin
          (stub_private_api
          params = create_task_params
          params[:workspace_id] = workspace_display_id
          ticket = create_ticket(:workspace_id => workspace_display_id)
          post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params))
          assert_response(201)
          result = parse_response(@response.body)
          expect(workspace_display_id).to(eq(result["task"]["workspace_id"])))
        ensure
          (ticket&.destroy)
        end
      end
      it("private create with inaccessible workspace id") do
        begin
          (stub_private_api
          new_ws = create_workspace
          params = create_task_params
          params[:workspace_id] = new_ws.display_id
          ticket = create_ticket(:workspace_id => workspace_display_id)
          post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params))
          assert_response(201)
          result = parse_response(@response.body)
          expect(new_ws.display_id).to(eq(result["task"]["workspace_id"])))
        ensure
          (ticket&.destroy)
        end
      end
      it("private create with workspace single mode") do
        begin
          (allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
          stub_private_api
          params = create_task_params
          ticket = create_ticket(:workspace_id => workspace_display_id)
          post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params))
          assert_response(201)
          result = parse_response(@response.body)
          expect(@account.itil_tasks.find_by(:display_id => result["task"]["id"]).workspace_id).to(be_truthy)
          expect(result["task"].key?("workspace_id")).to(eq(true)))
        ensure
          (ticket&.destroy)
        end
      end
      it("private create with invalid workspace id") do
        begin
          stub_private_api
          params = create_task_params
          params[:workspace_id] = 999999
          ticket = create_ticket(workspace_id: workspace_display_id)

          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))

          assert_response(400)

          result = parse_response(@response.body)['errors'].first
          expect(result['field']).to eq('workspace_id')
          expect(result['code']).to eq('invalid_value')
        ensure
          (ticket&.destroy)
        end
      end
      it("private update with workspace id") do
        begin
          (stub_private_api
          ticket = create_ticket(:workspace_id => workspace_display_id)
          task_obj = create_ticket_task(:owner_id => @agent.id, :ticket_id => ticket.id, :workspace_id => workspace_display_id)
          new_workspace = create_workspaces
          params_hash = update_ticket_task_params.merge(:workspace_id => new_workspace.display_id)
          put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, params_hash))
          assert_response(200)
          result = parse_response(@response.body)
          expect(new_workspace.display_id).to(eq(result["task"]["workspace_id"])))
        ensure
          (ticket&.destroy
          task_obj&.destroy)
        end
      end
      it("private update with workspace single mode") do
        begin
          (allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
          stub_private_api
          ticket = create_ticket(:workspace_id => workspace_display_id)
          task_obj = create_ticket_task(:owner_id => @agent.id, :ticket_id => ticket.id, :workspace_id => workspace_display_id)
          new_workspace = create_workspaces
          params_hash = update_ticket_task_params.merge(:workspace_id => new_workspace.display_id)
          put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, params_hash))
          assert_response(200)
          result = parse_response(@response.body)
          expect(result["task"].key?("workspace_id")).to(eq(true)))
        ensure
          (ticket&.destroy
          task_obj&.destroy)
        end
      end
      it("private update without workspace id") do
        begin
          (stub_private_api
          ticket = create_ticket(:workspace_id => workspace_display_id)
          task_obj = create_ticket_task(:owner_id => @agent.id, :ticket_id => ticket.id, :workspace_id => workspace_display_id)
          params_hash = update_ticket_task_params
          put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, params_hash))
          assert_response(200)
          result = parse_response(@response.body)
          expect(workspace_display_id).to(eq(result["task"]["workspace_id"])))
        ensure
          (ticket&.destroy
          task_obj&.destroy)
        end
      end
      it("private update with invalid workspace id") do
        begin
          stub_private_api
          ticket = create_ticket(:workspace_id => workspace_display_id)
          task_obj = create_ticket_task(:owner_id => @agent.id, :ticket_id => ticket.id, :workspace_id => workspace_display_id)
          params_hash = update_ticket_task_params.merge(:workspace_id => 999999999)
          put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, params_hash))
          assert_response(400)
        ensure
          (ticket&.destroy
          task_obj&.destroy)
        end
      end
    end
    it("show with invalid task id") do
      task_obj = task
      get(:show, controller_params(:id => "X", :ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets"))
      assert_response(404)
      expect("").to(eq(@response.body))
    end
    it("show with invalid parent id") do
      task_obj = task
      get(:show, controller_params(:id => task_obj.display_id, :ticket_id => "X", :type => "helpdesk_tickets"))
      assert_response(404)
      expect("").to(eq(@response.body))
    end
    it("show with invalid parent type") do
      begin
        (task_obj = task
        get(:show, controller_params(:id => task_obj.display_id, :ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets_invalid")))
      rescue => e
        expect("").to(eq(@response.body))
        expect("ActionController::UrlGenerationError").to(eq(e.class.to_s))
      end
    end
    it("show") do
      task_obj = task
      get(:show, controller_params(:id => task_obj.display_id, :ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets"))
      assert_response(200)
      task_obj.reload
      match_json(task_public_summary_pattern(task_obj))
    end

    it("index with invalid parent id") do
      get(:index, controller_params(:ticket_id => "X", :type => "helpdesk_tickets"))
      assert_response(404)
      expect("").to(eq(@response.body))
    end
    it("index with invalid query params") do
      task_obj = task
      get(:index, controller_params(:ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets", :status => "closed"))
      assert_response(400)
      actual_response = parse_response(@response.body)
      expect(actual_response).to(eq(invalid_response("status")))
    end
    it("index") do
      task_obj = task
      get(:index, controller_params(:ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets"))
      assert_response(200)
      actual_response = parse_response(@response.body)
      assert_operator(actual_response["tasks"].size, :>, 0)
    end
    it("create missing params") do
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, {}))
      assert_response(400)
    end
    it("create") do
      params = create_task_params
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params))
      assert_response(201)
      result = parse_response(@response.body)
      expect(1).to(eq(result["task"]["status"]))
      expect(params[:title]).to(eq(result["task"]["title"]))
      expect(params[:description]).to(eq(result["task"]["description"]))
    end

    it('create task with valid params having emoji in title') do
      params = create_task_params
      params[:title] = 'Valid Title 😄 with 4-byte emoji'
      post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
      assert_response(201)
      result = parse_response(@response.body)
      expect(params[:title]).to(eq(result['task']['title']))
    end

    it('create task with valid params having emoji in note') do
      params = create_task_params
      params[:description] = 'Valid Description 😄 with 4-byte emoji'
      post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
      assert_response(201)
      result = parse_response(@response.body)
      expect(params[:description]).to(eq(result['task']['description']))
    end

    it('create task with valid params having emoji in title and note') do
      params = create_task_params
      params[:title] = 'Valid Title with 🐼 4-byte emoji'
      params[:description] = 'Description with 🚀 4-byte emoji'
      post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
      assert_response(201)
      result = parse_response(@response.body)
      expect(params[:title]).to(eq(result['task']['title']))
      expect(params[:description]).to(eq(result['task']['description']))
    end

    it 'should throw 400 with invalid title during task create' do
      params = create_task_params
      params[:title] = 12345
      post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)
      assert_response(400)
      errors = JSON.parse(@response.body)['errors'][0]
      expect(errors['field']).to eq('title')
      expect(errors['code']).to eql('datatype_mismatch')
    end

    it 'should throw 400 with invalid description during task create' do
      params = create_task_params
      params[:description] = 12345
      post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)
      assert_response(400)
      errors = JSON.parse(@response.body)['errors'][0]
      expect(errors['field']).to eq('description')
      expect(errors['code']).to eql('datatype_mismatch')
    end

    it('create task with invalid params having emoji in title and note') do
      params = create_task_params
      params[:title] = 'Valid Title with 🐼 4-byte emoji'
      params[:description] = 'Valid Description with 🚀 4-byte emoji'
      post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
      assert_response(201)
      result = parse_response(@response.body)
      expect(params[:title]).to(eq(result['task']['title']))
      expect(params[:description]).to(eq(result['task']['description']))
    end

    it("create with correct ws should pass") do
      params = create_task_params
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params.merge!(:workspace_id => Workspace.primary_workspace.display_id)))
      assert_response(201)
    end
    it("create with incorrect ws should fail") do
      params = create_task_params
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params.merge!(:workspace_id => "0")))
      assert_response(400)
    end

    it 'task creation without title should fail' do
      params = create_task_params
      post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params.merge!(title: ''))
      assert_response(400)
    end

    it("create with invalid agent id") do
      params = create_task_params
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params.merge!(:agent_id => 999)))
      assert_response(400)
      actual_response = parse_response(@response.body)
      expect(actual_response).to(eq(invalid_agent_id_response("agent_id")))
    end
    it("create with invalid agent id and group id") do
      params = create_task_params
      group = create_group(@account)
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params.merge!(:agent_id => @agent.id, :group_id => group.id)))
      assert_response(400)
      actual_response = parse_response(@response.body)
      expect(actual_response).to(eq(invalid_agent_id_and_group_id_response("agent_id_and_group_id")))
    end
    it("create with agent id and group id") do
      params = create_task_params
      group = create_group_with_agents(@account, :agent_list => ([@agent.id]))
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params.merge!(:agent_id => @agent.id, :group_id => group.id)))
      assert_response(201)
      result = parse_response(@response.body)
      expect(1).to(eq(result["task"]["status"]))
      expect(params[:title]).to(eq(result["task"]["title"]))
      expect(params[:description]).to(eq(result["task"]["description"]))
    end
    it("create task with group id along with observer agent id") do
      params = create_task_params
      group = create_group_with_agents(@account, :agent_list => ([@agent.id]), :observer_list => ([@agent.id]))
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params.merge!(:agent_id => @agent.id, :group_id => group.id)))
      assert_response(400)
      result = parse_response(@response.body)["errors"].first
      expect(result["field"]).to(eq("agent_id_and_group_id"))
      expect(result["message"]).to(eq(I18n.t("itil.change.tasks.invalid_agent_group")))
    end
    it("create with description null") do
      params = { :title => Faker::Lorem.sentence(word_count: 4), :description => nil }
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params))
      assert_response(400)
      errors = JSON.parse(@response.body)["errors"][0]
      expect("description").to(eq(errors["field"]))
    end
    it("create with ola policy enabled to match default policy in case of missmatch of rule based ola") do
      stub_ola_policy
      default_ticket_ola = create_ola_policy(:parent_entity => (OlaPoliciesTestHelper::TICKET), :is_default => true, :workspace_id => global_workspace.display_id)
      params = create_task_params
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params))
      assert_response(201)
      result = parse_response(@response.body)
      expect(default_ticket_ola.id).to(eq(Itil::ItTask.find_by(:display_id => result["task"]["id"]).ola_policy_id))
    end
    it("create with ola policy disabled to not match any ola") do
      stub_ola_policy
      allow_any_instance_of(Account).to(receive(:ola_policy_enabled?).and_return(false))
      create_ola_policy(:parent_entity => (OlaPoliciesTestHelper::TICKET), :is_default => true, :workspace_id => global_workspace.display_id)
      params = create_task_params
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params))
      assert_response(201)
      result = parse_response(@response.body)
      expect(Itil::ItTask.find_by(:display_id => result["task"]["id"]).ola_policy_id).to(be_nil)

    end
    it("create with ola policy enabled to match rule based policy") do
      stub_ola_policy
      create_ola_policy(:parent_entity => (OlaPoliciesTestHelper::TICKET), :is_default => true, :workspace_id => global_workspace.display_id)
      params = create_task_params
      rule_bases_ticket_ola = create_ola_policy(:parent_entity => (OlaPoliciesTestHelper::TICKET), :conditions => ({ :any => ([{ :evaluate_on => "ticket_task_form", :name => "title", :operator => "is", :value => params[:title] }]) }), :workspace_id => global_workspace.display_id)
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, params))
      assert_response(201)
      result = parse_response(@response.body)
      expect(rule_bases_ticket_ola.id).to(eq(Itil::ItTask.find_by(:display_id => result["task"]["id"]).ola_policy_id))

    end
    it("update empty params") do
      params_hash = {}
      task_obj = task
      put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, params_hash))
      assert_response(400)
    end

    it('update with valid params having emoji in title') do
      task_obj = task
      params = update_ticket_task_params
      params[:title] = 'Valid Title 🏆 with 4-byte emoji'
      put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
      assert_response(200)
      result = parse_response(@response.body)
      expect(params[:title]).to(eq(result['task']['title']))
    end

    it('update with valid params having emoji in note') do
      task_obj = task
      params = update_ticket_task_params
      params[:description] = 'Valid description 🏆 with 4-byte emoji'
      put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
      assert_response(200)
      result = parse_response(@response.body)
      expect(params[:description]).to(eq(result['task']['description']))
    end

    it('update task with valid params having emoji in title and note') do
      task_obj = task
      params = update_ticket_task_params
      params[:title] = 'Valid Title 🐼 with 4-byte emoji'
      params[:description] = 'Valid description 🏆 with 4-byte emoji'
      put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
      assert_response(200)
      result = parse_response(@response.body)
      expect(params[:title]).to(eq(result['task']['title']))
      expect(params[:description]).to(eq(result['task']['description']))
    end

    it("update extra params invalid") do
      params_hash = update_ticket_task_params.merge(:junk => "test")
      put(:update, construct_params({ :id => task.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task) }, params_hash))
      assert_response(400)
      actual_response = parse_response(@response.body)
      expect(actual_response).to(eq(invalid_response("junk")))
    end
    it("update") do
      task_obj = task
      params_hash = update_ticket_task_params.merge(:notify_before => 1800)
      put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, params_hash))
      assert_response(200)
      result = parse_response(@response.body)
      expect(params_hash[:description]).to(eq(result["task"]["description"]))
      expect(1800).to(eq(result["task"]["notify_before"]))
      task_obj.reload
      match_json(task_public_summary_pattern(task_obj))
    end

    it("destroy invalid task id") do
      delete(:destroy, construct_params(:type => "helpdesk_tickets", :id => "78798", :ticket_id => ticket.display_id))
      assert_response(:missing)
    end
    it("destroy ticket task") do
      task_obj = task
      task_obj.update(:deleted => false)
      delete(:destroy, construct_params(:type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj), :id => task_obj.display_id))
      assert_response(204)
      expect("").to(eq(@response.body))
    end
    it("destroy deleted") do
      n = task
      n.update_column(:deleted, true)
      delete(:destroy, construct_params(:id => n.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(n)))
      assert_response(404)
      n.update_column(:deleted, false)
    end
    it("mandatory custom field validation") do
      task_obj = task
      delete_custom_fields
      create_custom_field(:string, :field_options => ({ :required_for_create => "true" }), :column_name => "gf_blob01")
      create_custom_field(:text, :column_name => "gf_blob15")
      put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, :custom_fields => ({ :custom_text => Faker::Lorem.paragraph })))
      assert_response(400)
      errors = JSON.parse(@response.body)["errors"][0]
      expect("custom_string").to(eq(errors["field"]))
      expect("missing_field").to(eq(errors["code"]))
      expect("It should be of type String").to(eq(errors["message"]))
    end
    it("mandatory dropdown field validation") do
      task_obj = task
      delete_custom_fields
      create_opts = { :field_options => ({ :required_for_create => "true" }), :choices => ([{ :id => "1", :value => Faker::Name.name, :position => 1 }]) }
      create_custom_field(:dropdown, create_opts)
      create_custom_field(:text, :column_name => "gf_blob15")
      put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, :custom_fields => ({ :custom_text => Faker::Lorem.paragraph })))
      assert_response(400)
      errors = JSON.parse(@response.body)["errors"][0]
      expect("dropdown").to(eq(errors["field"]))
    end
    it("mandatory dropdown field validation in formserv") do
      task_obj = task
      delete_custom_fields
      create_opts = { required: true, field_options: {required_for_create: true, required_for_closure: true}, choices: [{ id: 1, value: Faker::Name.name, position: 1 }] }
      create_custom_field(:dropdown, create_opts)
      create_custom_field(:text, :column_name => "gf_blob15")
      put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, :custom_fields => ({ :custom_text => Faker::Lorem.paragraph })))
      assert_response(400)
      errors = JSON.parse(@response.body)["errors"][0]
      expect('dropdown').to(eq(errors['field']))
      expect(errors['field']).to eq('dropdown')
      expect(errors['code']).to eq('missing_field')
    end
    it("mandatory custom field validation for closure") do
      task_obj = task
      delete_custom_fields
      create_custom_field(:string, :field_options => ({ :required_for_closure => "true" }), :column_name => "gf_blob01")
      create_custom_field(:text, :column_name => "gf_blob15")
      put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, :status => 3, :custom_fields => ({ :custom_text => Faker::Lorem.paragraph })))
      assert_response(400)
      errors = JSON.parse(@response.body)["errors"][0]
      expect("custom_string").to(eq(errors["field"]))
      expect("missing_field").to(eq(errors["code"]))
      expect("It should be of type String").to(eq(errors["message"]))
    end
    it("private show with invalid task id") do
      stub_private_api
      task_obj = task
      get(:show, controller_params(:id => "X", :ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets"))
      assert_response(404)
      expect("").to(eq(@response.body))
    end
    it("private show with invalid parent id") do
      stub_private_api
      task_obj = task
      get(:show, controller_params(:id => task_obj.display_id, :ticket_id => "X", :type => "helpdesk_tickets"))
      assert_response(404)
      expect("").to(eq(@response.body))
    end
    it("private show with invalid parent type") do
      begin
        (stub_private_api
        task_obj = task
        get(:show, controller_params(:id => task_obj.display_id, :ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets_invalid")))
      rescue => e
        expect("").to(eq(@response.body))
        expect("ActionController::UrlGenerationError").to(eq(e.class.to_s))
      end
    end
    it("private index with invalid parent id") do
      stub_private_api
      get(:index, controller_params(:ticket_id => "X", :type => "helpdesk_tickets"))
      assert_response(404)
      expect("").to(eq(@response.body))
    end
    it("private index with invalid status filter") do
      stub_private_api
      task_obj = task
      get(:index, controller_params(:ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets", :status => "invalid"))
      assert_response(400)
      actual_response = parse_response(@response.body)
      expect(actual_response).to(eq(invalid_response('status', "It should be one of these values: 'open_or_inprogress,closed,unresolved'", 'invalid_value')))
    end
    it("private index") do
      stub_private_api
      task_obj = task
      get(:index, controller_params(:ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets"))
      assert_response(200)
      actual_response = parse_response(@response.body)
      assert_operator(actual_response["tasks"].size, :>, 0)
    end

    it("private index with status filter") do
      stub_private_api
      task_obj = task
      get(:index, controller_params(:ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets", :status => "open_or_inprogress"))
      assert_response(200)
      actual_response = parse_response(@response.body)
      assert_operator(actual_response["tasks"].size, :>, 0)
      # task_obj.status = 3
      # task_obj.save
      update_task(task_obj, {status: 3})
      get(:index, controller_params(:ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets", :status => "closed"))
      assert_response(200)
      actual_response = parse_response(@response.body)
      assert_operator(actual_response["tasks"].size, :>, 0)
    end

    it("private index with ticket status") do
      stub_private_api
      task_obj = task
      get(:index, controller_params(:ticket_id => ticket_display_id(task_obj), :type => "helpdesk_tickets", :status => "open_or_inprogress"))
      assert_response(200)
      actual_response = parse_response(@response.body)
      assert_operator(actual_response["tasks"].size, :>, 0)
    end
    it("private create missing params") do
      stub_private_api
      post(:create, construct_params({ :type => "helpdesk_tickets", :ticket_id => ticket.display_id }, {}))
      assert_response(400)
    end
    it('private create') do
      stub_private_api
      params = create_task_params
      post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
      assert_response(201)
      result = parse_response(@response.body)
      expect(1).to(eq(result['task']['status']))
      expect(params[:title]).to(eq(result['task']['title']))
      expect(params[:description]).to(eq(result['task']['description']))
    end
    it 'private create with given workspace id' do
      stub_private_api
      params = create_task_params
      params[:workspace_id] = 2
      post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
      assert_response(201)
      actual_response = parse_response(@response.body)
      expect(actual_response['task']['workspace_id']).to eq(2)
    end
    it("private update empty params") do
      stub_private_api
      params_hash = {}
      task_obj = task
      put(:update, construct_params({ :id => task_obj.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj) }, params_hash))
      assert_response(400)
    end
    it("private update extra params invalid") do
      stub_private_api
      params_hash = update_ticket_task_params.merge(:junk => "test")
      put(:update, construct_params({ :id => task.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(task) }, params_hash))
      assert_response(400)
      actual_response = parse_response(@response.body)
      expect(actual_response).to(eq(invalid_response("junk")))
    end
    it 'private update with workspace id' do
      stub_private_api
      task_obj = create_ticket_task(owner_id: @agent.id, ticket_id: ticket.id)
      params_hash = update_ticket_task_params.merge(workspace_id: 2)
      put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash))
      assert_response(200)
      actual_response = parse_response(@response.body)
      expect(actual_response['task']['workspace_id']).to eq(2)
    end
    it("private destroy invalid task id") do
      stub_private_api
      delete(:destroy, construct_params(:type => "helpdesk_tickets", :id => "78798", :ticket_id => ticket.display_id))
      assert_response(:missing)
    end
    it("private destroy ticket task") do
      stub_private_api
      task_obj = task
      task_obj.update(:deleted => false)
      delete(:destroy, construct_params(:type => "helpdesk_tickets", :ticket_id => ticket_display_id(task_obj), :id => task_obj.display_id))
      assert_response(204)
      expect("").to(eq(@response.body))
    end
    it("private destroy deleted") do
      stub_private_api
      n = task
      n.update_column(:deleted, true)
      delete(:destroy, construct_params(:id => n.display_id, :type => "helpdesk_tickets", :ticket_id => ticket_display_id(n)))
      assert_response(404)
      n.update_column(:deleted, false)
    end
    it("private index with filter automation") do
      stub_private_api
      test_ticket = ticket
      test_ticket.itil_tasks.destroy_all
      task_a = create_ticket_task(:owner_id => @agent.id, :ticket_id => test_ticket.id)
      task_b = create_ticket_task(:owner_id => @agent.id, :ticket_id => test_ticket.id)
      tasks = [task_a, task_b]
      get(:index, controller_params(:ticket_id => test_ticket.display_id, :type => "helpdesk_tickets", :filter => "autocomplete"))
      assert_response(200)
      expect(Itil::ItTaskBlueprint.render_as_hash(tasks, :view => :autocomplete, :root => :tasks).to_json).to(eq(@response.body))
    end
    it("private index with filter search") do
      stub_private_api
      test_ticket = ticket
      test_ticket.itil_tasks.destroy_all
      task_a = create_ticket_task(:owner_id => @agent.id, :ticket_id => test_ticket.id)
      task_b = create_ticket_task(:owner_id => @agent.id, :ticket_id => test_ticket.id)
      tasks = [task_a, task_b]
      allow_any_instance_of(::Search::V2::QueryHandler).to(receive(:query_results).and_return(tasks))
      get(:index, controller_params(:q => tasks.first.title, :ticket_id => test_ticket.display_id, :type => "helpdesk_tickets", :filter => "autocomplete"))
      assert_response(200)
      assert_includes(response.body, tasks.first.title)
    end
    it('create task for archived ticket') do
      begin
        (stub_public_api
         allow(Config).to(receive(:archival).and_return(Config.new(config: ({ archive_ticket_after: 0 }))))
         allow_any_instance_of(Account).to(receive(:ticket_archival?).and_return(true))
         ticket = create_ticket(status: 5, requester_id: @agent.id)
         params = create_task_params
         Archive::TicketWorker.new.perform(ticket_id: ticket.id)
         post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
         assert_response(403)
         response_body = JSON.parse(response.body)
         expect(response_body['message']).to(eq(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])))
      ensure
      end
    end

    # it('update task for archived ticket') do
    #   begin
    #     (stub_public_api
    #      allow(Config).to(receive(:archival).and_return(Config.new(config: ({ archive_ticket_after: 0 }))))
    #      allow_any_instance_of(Account).to(receive(:ticket_archival?).and_return(true))
    #      allow_any_instance_of(Lego::ArchivedRecord).to(receive(:id).and_return(Faker::Lorem.characters(number: 6)))
    #      allow_any_instance_of(Lego::ArchivedRecord).to(receive(:save).and_return(true))
    #      ticket = create_ticket(status: 5, requester_id: @agent.id)
    #      task_obj = task
    #      Archive::TicketWorker.new.perform(ticket_id: ticket.id)
    #      params_hash = update_ticket_task_params.merge(notify_before: 1800)
    #      put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash))
    #      assert_response(403)
    #      response_body = JSON.parse(response.body)
    #      expect(response_body['message']).to(eq(ErrorConstants::ERROR_MESSAGES[:cant_perform_action_on_archived_ticket])))
    #   ensure
    #     (task_obj&.destroy)
    #   end
    # end

    context 'Task update scenario in MSP account', account_mode: :msp do
      let(:client1) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
      let(:client2) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
      let(:ticket) { create_ticket(responder_id: nil, workspace_id: client1.display_id) }
      let(:task) { create_ticket_task(ticket_id: ticket.id, workspace_id: client1.display_id, skip_validation: true) }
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
        stub_private_api
      end

      it 'should not update the task to a owner who does not have access to the client' do
        old_owner_id = task.owner_id
        params_hash = update_ticket_task_params.merge(owner_id: agent2.id)
        put :update, construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task) }, params_hash)
        expect(response).to have_http_status(:bad_request)
        expect(task.reload.owner_id).to eq(old_owner_id)
        expect(parsed_response['errors'][0]['message']).to eq("Task owner does not have access to the workspace ID - #{task.workspace.display_id}")
      end

      it 'should update the task to a owner who has access to the client' do
        params_hash = update_ticket_task_params.merge(owner_id: agent1.id)
        put :update, construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task) }, params_hash)
        expect(response).to have_http_status(:ok)
        expect(task.reload.owner_id).to eq(agent1.id)
      end

      it 'should return validation error when owner_id is invalid (owner does not exist)' do
        old_owner_id = task.owner_id
        params_hash = update_ticket_task_params.merge(owner_id: 999_999_999)
        put :update, construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task) }, params_hash)
        expect(response).to have_http_status(:bad_request)
        expect(task.reload.owner_id).to eq(old_owner_id)
        expect(parsed_response['errors'][0]['message']).to eq(I18n.t('itil.change.tasks.invalid_agent'))
      end
    end

    context 'Sanitize task description' do

      it 'should not sanitize description content through Public API' do
        stub_public_api
        ticket_obj = ticket
        params = create_task_params
        params[:description] = '<div dir="ltr"> Description with <br> html content <br></div>'
        post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params)
        assert_response(201)
        result = JSON.parse(response.body)
        expect(result['task']['description']).to eq('<div dir="ltr"> Description with <br> html content <br></div>')
      end

      it 'should not sanitize description content through private API' do
        stub_private_api
        ticket_obj = ticket
        params = create_task_params
        params[:description] = '<div dir=\"ltr\"> Description with <br> html content </br></div>'
        post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params)
        assert_response(201)
        result = JSON.parse(response.body)
        expect(result['task']['description']).to eq("<div dir=\"\\&quot;ltr\\&quot;\"> Description with <br> html content <br></div>")
      end

      it 'should clean the description content through Public API' do
        stub_public_api
        ticket_obj = ticket
        params = create_task_params
        params[:description] = '<div><video src="video.mp4" width="640" height="480" controls></video><p>Some text</p></div>'
        post :create, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params)[:params]
        assert_response(201)
        result = JSON.parse(response.body)
        expect(result['task']['description']).to eq('<div><p>Some text</p></div>')
      end

      it 'should clean the description content through private API' do
        stub_private_api
        ticket_obj = ticket
        params = create_task_params
        params[:description] = '<div><video src="video.mp4" width="640" height="480" controls></video><p>Some text</p></div>'
        post :create, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params)[:params]
        assert_response(201)
        result = JSON.parse(response.body)
        expect(result['task']['description']).to eq('<div><p>Some text</p></div>')
      end
    end

    context 'Task custom status' do

      context 'Flag enabled scenario' do

        before_all do
          form.destroy if form
          task_fields = FormService::ItTaskFields.get_default_fields
          task_fields.detect { |field|  field[:name] == 'status' }[:choices] = ticket_task_statuses
          task_form = @account.safe_send('build_ticket_task_form', name: 'Ticket Task Form', fields: task_fields)
          task_form.save!
          @account.clear_task_fields_from_cache(:ticket)
        end

        before(:each) do
          set_private_api
        end

        before(:each) do
          stub_private_api
        end

        it 'should be able to create task with custom status' do
          params = create_task_params({ status: 11 })
          post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)
          assert_response(201)
          result = parse_response(@response.body)
          expect(result['task']['title']).to eq(params[:title])
          expect(result['task']['description']).to eq(params[:description])
          expect(result['task']['status']).to eq(11)
        end

        it 'should throw validation while creating task with soft deleted status' do
          set_public_api
          params = create_task_params({ status: 13 })
          post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)
          assert_response(400)
          errors = JSON.parse(@response.body)['errors'][0]
          expect(errors['field']).to eq('status')
          expect(errors['code']).to eql('invalid_value')
          expect(errors['message']).to eql("It should be one of these values: '#{Task::Status.fetch_active_status_ids('ticket').join(",")}'")
        end

        it 'should be able to update task with custom status' do
          task_obj = task
          params_hash = update_ticket_task_params.merge(status: 11)
          put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash)
          assert_response(200)
          result = parse_response(@response.body)
          expect(result['task']['status']).to(eq(11))
        end

        it 'should throw validation while updating task with soft deleted status' do
          set_public_api
          task_obj = task
          params_hash = update_ticket_task_params.merge(status: 13)
          put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash)
          assert_response(400)
          errors = JSON.parse(@response.body)['errors'][0]
          expect(errors['field']).to eq('status')
          expect(errors['code']).to eql('invalid_value')
          expect(errors['message']).to eql("It should be one of these values: '#{Task::Status.fetch_active_status_ids('ticket').join(",")}'")
        end

        it 'should throw validation while updating task when its already mapped with soft deleted status' do
          params = create_task_params({ status: 1})
          post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)
          assert_response(201)
          result = parse_response(@response.body)
          task_obj = @account.itil_tasks.find_by(display_id: result['task']['id'])
          task_obj.status = 6 # updating to soft delted status
          task_obj.save(validate: false)
          params_hash = update_ticket_task_params.merge(notify_before: 1800)
          put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash)
          errors = JSON.parse(@response.body)['errors'][0]
          expect(errors['field']).to eq('status')
          expect(errors['code']).to eql('invalid_value')
          expect(errors['message']).to eql("It should be one of these values: '#{Task::Status.fetch_active_status_ids('ticket').join(",")}'")
        end

        it 'should update due_by date when task is created with off state and moved to on state' do
          Timecop.freeze do
            stub_ola_policy
            default_ticket_ola = create_ola_policy(parent_entity: (OlaPoliciesTestHelper::TICKET), is_default: true, workspace_id: global_workspace.display_id)
            params = create_task_params({status: 12})
            post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
            assert_response(201)
            result = parse_response(@response.body)
            task_obj = Itil::ItTask.find_by(display_id: result['task']['id'])
            due_by_date = task_obj.due_date
            expect(task_obj.ola_policy_id).to eql(default_ticket_ola.id)
            params_hash = update_ticket_task_params.merge(status: 11)
            put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash))
            assert_response(200)
            expect(task_obj.reload.due_date).to eql(due_by_date)
          end
        end

        it 'should not update due_by date when custom status is moved from on to off state' do
          stub_ola_policy
          default_ticket_ola = create_ola_policy(parent_entity: (OlaPoliciesTestHelper::TICKET), is_default: true, workspace_id: global_workspace.display_id)
          params = create_task_params({status: 11})
          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
          assert_response(201)
          result = parse_response(@response.body)
          task_obj = Itil::ItTask.find_by(display_id: result['task']['id'])
          due_by_date = task_obj.due_date
          expect(task_obj.ola_policy_id).to eql(default_ticket_ola.id)
          params_hash = update_ticket_task_params.merge(status: 12)
          put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash))
          assert_response(200)
          #expect(task_obj.reload.due_date).not_to eq(due_by_date)
        end

        it 'should update due_by date when task is moved from off state to completed' do
          stub_ola_policy
          create_ola_policy(parent_entity: (OlaPoliciesTestHelper::TICKET), is_default: true, workspace_id: global_workspace.display_id)
          task_obj = task
          due_by_date = task_obj.due_date
          task_obj.status = 12
          task_obj.save
          params_hash = update_ticket_task_params.merge(status: Export::Project::Constants::TASK_STATUS.to_h[:completed])
          allow_any_instance_of(Itil::ItTask).to receive(:resolution_time_by_bhrs).and_return(600)
          put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash)
          assert_response(200)
          expect(task_obj.reload.due_date).to_not eql(due_by_date)
        end

        it 'should not update soft deleted status to task through public API' do
          stub_public_api
          task_obj = task
          params_hash = update_ticket_task_params.merge(status: 13)
          put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash)
          assert_response(400)
          errors = JSON.parse(@response.body)['errors'][0]
          expect(errors['field']).to eq('status')
          expect(errors['code']).to eql('invalid_value')
          expect(errors['message']).to eql("It should be one of these values: '#{Task::Status.fetch_active_status_ids('ticket').join(",")}'")
        ensure
          stub_private_api
        end
      end

      context 'Flag disabled scenario' do
        before_all do
          form.destroy if form
          task_form = @account.safe_send('build_ticket_task_form', name: 'Ticket Task Form', fields: FormService::ItTaskFields.get_default_fields)
          task_form.save!
        end

        before(:each) do
          stub_private_api
        end

        it 'should throw validation while creating task other than default statuses' do
          params = create_task_params({ status: rand(1000..2000) })
          post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)
          assert_response(400)
          errors = JSON.parse(@response.body)['errors'][0]
          expect(errors['field']).to eq('status')
          expect(errors['code']).to eql('invalid_value')
          expect(errors['message']).to eql("It should be one of these values: '1,2,3,4'")
        end
      end
    end

    context 'Task sequencing - Blocked Status' do

      before(:each) do
        stub_private_api
      end
      before_all do
        @account.reload
        form.destroy if form
        task_fields = FormService::ItTaskFields.get_default_fields
        task_fields.detect { |field|  field[:name] == 'status' }[:choices] = ticket_task_statuses
        task_form = @account.safe_send('build_ticket_task_form', name: 'Ticket Task Form', fields: task_fields)
        task_form.save!
        @account.reload
        @account.clear_task_fields_from_cache(:ticket)
      end

      it 'should be able to create task with blocked status' do
        params = create_task_params({ status: 4 })
        post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)
        assert_response(201)
        result = parse_response(@response.body)
        expect(result['task']['title']).to eq(params[:title])
        expect(result['task']['description']).to eq(params[:description])
        expect(result['task']['status']).to eq(4)
      end

      it 'should be able to update task with blocked status' do
        task_obj = task
        params_hash = update_ticket_task_params.merge(status: 4)
        put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash)
        assert_response(200)
        result = parse_response(@response.body)
        expect(result['task']['status']).to(eq(4))
      end

      it 'should be able to update blocked status to task through public API' do
        task_obj = task
        params_hash = update_ticket_task_params.merge(status: 4)
        put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash)
        assert_response(200)
        result = parse_response(@response.body)
        expect(result['task']['status']).to eq(4)
      end
    end

    context 'Task sequencing - Enable/Disable Dependency Scenarios' do

      before(:each) do
        stub_private_api
      end

      before_all do
        form.destroy if form
        task_fields = FormService::ItTaskFields.get_default_fields
        task_fields.detect { |field|  field[:name] == 'status' }[:choices] = ticket_task_statuses
        task_form = @account.safe_send('build_ticket_task_form', name: 'Ticket Task Form', fields: task_fields)
        task_form.save!
        @account.clear_task_fields_from_cache(:ticket)
      end

      it 'should be able to update task with blocked status when task_sequencing flag is enabled and dependency is not enabled' do
        task_obj = task
        params_hash = update_ticket_task_params.merge(status: 4)
        put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash)
        assert_response(200)
        result = parse_response(@response.body)
        expect(result['task']['status']).to(eq(4))
      end

      it 'tasks should get stacked one after the other in no dependency mode' do
        ticket_obj = ticket
        open_tasks, completed_tasks, expected_pattern = [], [], []
        3.times do
          open_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
        end
        3.times do
          completed_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
        end
        (open_tasks + completed_tasks).each_with_index do |task, idx|
          expected_pattern << {id: task.display_id, status: task.status, stack_rank: task.stack_rank}
        end
        get :index, controller_params(ticket_id: ticket_obj.display_id, type: 'helpdesk_tickets')
        assert_response(200)
        resultant_tasks = JSON.parse(response.body)['tasks']
        expect(resultant_tasks).not_to be_empty
        resultant_tasks.each_with_index do |task, idx|
          expect(task['id']).to eq(expected_pattern[idx][:id])
          expect(task['status']).to eq(expected_pattern[idx][:status])
          expect(task['stack_rank']).to eq(expected_pattern[idx][:stack_rank])
        end
      end

      it 'completed tasks should get stacked at the top when dependency is enabled and YES option is chosen' do
        ticket_obj = ticket
        open_tasks, completed_tasks, expected_pattern = [], [], []
        3.times do
          open_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
        end
        3.times do
          completed_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
        end
        stack_rank = 0
        completed_tasks.each_with_index do |task, idx|
          expected_pattern << {id: task.display_id, status: task.status, stack_rank: stack_rank+=1}
        end
        expected_pattern <<  {id: open_tasks[0].display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: stack_rank+=1}
        (1..2).each do |idx|
          expected_pattern << {id: open_tasks[idx].display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: stack_rank+=1}
        end
        put :update_dependency, construct_params(ticket_id: ticket_obj.display_id, type: 'helpdesk_tickets', dependency_type: 1, retain_completed_tasks: true)
        assert_response(200)
        expect(ticket_obj.task_dependency).to be_present
        expect(ticket_obj.task_dependency.finish_to_start_dependency?).to eq(true)
        resultant_tasks = JSON.parse(response.body)['tasks']
        expect(resultant_tasks).not_to be_empty
        resultant_tasks.each_with_index do |task, idx|
          expect(task['id']).to eq(expected_pattern[idx][:id])
          expect(task['status']).to eq(expected_pattern[idx][:status])
          expect(task['stack_rank']).to eq(expected_pattern[idx][:stack_rank])
        end
      end

      it 'should enforce dependency settings without reordering when dependency is enabled and NO option is chosen' do
        ticket_obj = ticket
        open_tasks, completed_tasks, expected_pattern = [], [], []
        3.times do
          open_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
        end
        3.times do
          completed_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
        end
        stack_rank = 0
        expected_pattern << {id: open_tasks[0].display_id, status: open_tasks[0].status, stack_rank: stack_rank+=1}
        (open_tasks[1..-1] + completed_tasks).each_with_index do |task, idx|
          expected_pattern << {id: task.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: stack_rank+=1}
        end
        (1..2).each do |idx|
          expected_pattern << {id: open_tasks[idx].display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: stack_rank+=1}
        end
        put :update_dependency, construct_params(ticket_id: ticket_obj.display_id, type: 'helpdesk_tickets', dependency_type: 1, retain_completed_tasks: false)
        assert_response(200)
        expect(ticket_obj.task_dependency).to be_present
        expect(ticket_obj.task_dependency.finish_to_start_dependency?).to eq(true)
        resultant_tasks = JSON.parse(response.body)['tasks']
        expect(resultant_tasks).not_to be_empty
        resultant_tasks.each_with_index do |task, idx|
          expect(task['id']).to eq(expected_pattern[idx][:id])
          expect(task['status']).to eq(expected_pattern[idx][:status])
          expect(task['stack_rank']).to eq(expected_pattern[idx][:stack_rank])
        end
      end

      it 'when a task has been marked as completed it should open the subsequent task when dependency is enabled' do
        ticket_obj = ticket
        open_tasks, completed_tasks = [], []
        3.times do
          open_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
        end
        3.times do
          completed_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
        end
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
        Task::TaskActionService.call(parent_obj: ticket_obj, options: {retain_completed_tasks: true}, skip_validation: true)
        Task::TaskActionService.call(parent_obj: ticket_obj, task_params: {status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]}, item: open_tasks[0], skip_validation: true)
        get :index, controller_params(ticket_id: ticket_obj.display_id, type: 'helpdesk_tickets')
        resultant_tasks = JSON.parse(response.body)['tasks']
        expect(resultant_tasks).not_to be_empty
        opened_task = open_tasks[1]
        expect(opened_task.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
      end

      it 'when dependency is enabled and a task is marked as blocked, the task cannot be set with non-blocked status if the previous task is not completed' do
        ticket_obj = ticket
        open_tasks, completed_tasks = [], []
        3.times do
          open_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
        end
        3.times do
          completed_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
        end
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
        Task::TaskActionService.call(parent_obj: ticket_obj, options: {retain_completed_tasks: true}, skip_validation: true)
        params_hash = update_ticket_task_params.merge(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
        put :update, construct_params({ id: open_tasks[1].display_id, type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(400)
        response_body = JSON.parse(response.body)
        expect(response_body['errors'].first['code']).to eq('task_sequencing_status_failure')
      end

      it 'when dependency is enabled, user cannot explicitly set a status as blocked' do
        ticket_obj = ticket
        open_tasks, completed_tasks = [], []
        3.times do
          open_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
        end
        3.times do
          completed_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
        end
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
        Task::TaskActionService.call(parent_obj: ticket_obj, options: {retain_completed_tasks: true}, skip_validation: true)
        params_hash = update_ticket_task_params.merge(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
        put :update, construct_params({ id: completed_tasks[0].display_id, type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(400)
        response_body = JSON.parse(response.body)
        expect(response_body['errors'].first['code']).to eq('task_sequencing_blocked_status')
      end

      it 'when dependency is enabled and a task is created via public api, the task status should get set based on the dependency conditions' do
        stub_private_api
        ticket_obj = ticket
        open_tasks, completed_tasks = [], []
        3.times do
          open_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
        end
        3.times do
          completed_tasks << create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
        end
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
        Task::TaskActionService.call(parent_obj: ticket_obj, options: {retain_completed_tasks: true}, skip_validation: true)
        params = create_task_params({ status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open] })
        post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params)
        assert_response(201)
        response_body = JSON.parse(response.body)['task']
        expect(response_body['status']).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
      end
    end

    context 'Task sequencing - Drag and Drop Scenarios' do

      before_all do
        @account.reload
        form.destroy if form
        task_fields = FormService::ItTaskFields.get_default_fields
        task_fields.detect { |field|  field[:name] == 'status' }[:choices] = ticket_task_statuses
        task_form = @account.safe_send('build_ticket_task_form', name: 'Ticket Task Form', fields: task_fields)
        task_form.save!
        @account.reload
        @account.clear_task_fields_from_cache(:ticket)
      end

      before(:each) do
        stub_private_api
      end

      context 'upward move' do
        it 'drag and drop to top' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

          # moving task4 to top
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task4.display_id, reorder_params: reorder_params(nil, task1), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task2 to top
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task2.display_id, reorder_params: reorder_params(nil, task1), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task4 to top(head - duplicate stack rank)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = Task::TaskCreateService.call(task_params: { title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task4.display_id, reorder_params: reorder_params(nil, task1), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving completed task to top
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = Task::TaskCreateService.call(task_params: {title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id}, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task3.display_id, reorder_params: reorder_params(nil, task1), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 3},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all
        end

        it 'drag and drop b/w tasks of unique stack rank' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

          # moving task4 b/w task2 and task3 (non blocked and blocked)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { reorder_params: reorder_params(task2, task3), action: 'update', id: task4.display_id }
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task4 b/w task1 and task2 (completed and non blocked)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { reorder_params: reorder_params(task1, task2), action: 'update', id: task4.display_id }
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task4 b/w task2 and task3 (blocked and blocked)
          task1 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { reorder_params: reorder_params(task2, task3), action: 'update', id: task4.display_id }
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task4 b/w task1 and task2 (completed and completed)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { reorder_params: reorder_params(task1, task2), action: 'update', id: task4.display_id}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all
        end

        it 'drag and drop b/w tasks of duplicate stack rank' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

          # moving task4 b/w task2 and task3(non bocked statuses)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = Task::TaskCreateService.call(task_params: { title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count}).item
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task4.display_id, reorder_params: reorder_params(task2, task3), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task4 b/w task1 and task2 (blocked and completed)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = Task::TaskCreateService.call(task_params: { title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task3 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task4.display_id, reorder_params: reorder_params(task1, task2), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task4 b/w task2 and task3 (blocked and blocked)
          task1 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task4.display_id, reorder_params: reorder_params(task2, task3), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all
        end

        it 'drag and drop b/w tasks of duplicate stack rank b/w tasks of unique stack rank' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

          # moving task5 b/w task2 and task3 (non blocked and blocked)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task5 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task6 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

          params_hash = { id: task5.display_id, reorder_params: reorder_params(task2, task3), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
            {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 5},
            {id: task6.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 5}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task4 b/w task1 and task2 (completed and non blocked)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

          params_hash = { id: task4.display_id, reorder_params: reorder_params(task1, task2), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task5 b/w task2 and task3 (blocked and blocked)
          task1 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task5 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

          params_hash = { id: task5.display_id, reorder_params: reorder_params(task2, task3), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 5}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task4 b/w task1 and task2 (completed and completed)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id}, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task5 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

          params_hash = { id: task4.display_id, reorder_params: reorder_params(task1, task2), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4},
            {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all
        end

        it 'drag and drop b/w tasks of duplicate stack rank b/w tasks of duplicate stack rank' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

          # moving task5 b/w task2 and task3 (non blocked)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = Task::TaskCreateService.call(task_params: { title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task5 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task6 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

          params_hash = { id: task5.display_id, reorder_params: reorder_params(task2, task3), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
            {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task6.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task5 b/w task1 and task2 (b/w completed tasks)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = Task::TaskCreateService.call(task_params: {title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task3 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = Task::TaskCreateService.call(task_params: { title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task5 = Task::TaskCreateService.call(task_params: { title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

          params_hash = { id: task5.display_id, reorder_params: reorder_params(task1, task2), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task5 b/w task2 and task3 (b/w blocked)
          task1 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task5 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id}, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

          params_hash = { id: task5.display_id, reorder_params: reorder_params(task2, task3), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task4 b/w task1 and task2
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = Task::TaskCreateService.call(task_params: { title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task3 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = Task::TaskCreateService.call(task_params: { title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task5 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task6 = Task::TaskCreateService.call(task_params: { title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 3, user_id: @agent.id}, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

          params_hash = { id: task4.display_id, reorder_params: reorder_params(task1, task2), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2},
            {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 3},
            {id: task6.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 3}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all
        end
      end

      context 'downward move' do

        it 'drag and drop to bottom' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

          # moving completed to bottom
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task1.display_id, reorder_params: reorder_params(task4, nil), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task2 to bottom
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task2.display_id, reorder_params: reorder_params(task4, nil), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task1 to bottom(bottom - duplicate stack rank)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

          params_hash = { id: task1.display_id, reorder_params: reorder_params(task4, nil), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving blocked task to bottom
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task3.display_id, reorder_params: reorder_params(task4, nil), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving b/w all completed
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task1.display_id, reorder_params: reorder_params(task4, nil), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 3},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task3 to bottom
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task3.display_id, reorder_params: reorder_params(task4, nil), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 3},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all
        end

        it 'drag and drop b/w tasks of unique stack rank' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

          # moving task1 b/w task2 and task3 (non blocked and blocked)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { reorder_params: reorder_params(task2, task3), action: 'update', id: task1.display_id }
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task1 b/w task2 and task3 (completed and non blocked)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { reorder_params: reorder_params(task2, task3), action: 'update', id: task1.display_id }
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 3},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task2 b/w task3 and task4 (blocked and blocked)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { reorder_params: reorder_params(task3, task4), action: 'update', id: task2.display_id }
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task1 b/w task2 and task3 (completed and completed)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { reorder_params: reorder_params(task2, task3), action: 'update', id: task1.display_id}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 3},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 4}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all
        end

        it 'drag and drop b/w tasks of duplicate stack rank' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

          # moving task1 b/w task2 and task3(non bocked statuses)
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = Task::TaskCreateService.call(task_params: { title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task1.display_id, reorder_params: reorder_params(task2, task3), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task1 b/w task3 and task4
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

          params_hash = { id: task1.display_id, reorder_params: reorder_params(task3, task4), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all

          # moving task1 b/w task2 and task3 (blocked and blocked)
          task1 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = { id: task1.display_id, reorder_params: reorder_params(task2, task3), action: 'update'}
          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)

          expected_pattern = [
            {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
            {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
            {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
            {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2}
          ]
          validate_task_response(response, expected_pattern)
          ticket_obj.reload.itil_tasks.destroy_all
        end
      end
    end

    context 'Task sequencing - Input stack rank' do

      before_all do
        form.destroy if form
        task_fields = FormService::ItTaskFields.get_default_fields
        task_fields.detect { |field|  field[:name] == 'status' }[:choices] = ticket_task_statuses
        task_form = @account.safe_send('build_ticket_task_form', name: 'Ticket Task Form', fields: task_fields)
        task_form.save!
        @account.clear_task_fields_from_cache(:ticket)
      end

      before(:each) do
        stub_private_api
      end

      it 'input stack rank to top(1)' do
        ticket_obj = ticket
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

        # moving task4 to top
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task4.display_id, stack_rank: 1, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving task3 to top
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task3.display_id, stack_rank: 1, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving task4 to top(head - duplicate stack rank)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = Task::TaskCreateService.call(task_params: { title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task4.display_id, stack_rank: 1, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving completed task to top
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = Task::TaskCreateService.call(task_params: {title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id}, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task3.display_id, stack_rank: 1, action: 'update'}
        params = construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id, stack_rank: 1 }, params_hash)
        put :update_tasks, params
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all
      end

      it 'input stack rank other than top(1)' do
        ticket_obj = ticket
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

        # moving task5 b/w task2 and task3 (non blocked and blocked)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task5 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task5.display_id, stack_rank: 3, action: 'update' }
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
          {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 5}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving task4 b/w task1 and task2 (completed and non blocked)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task4.display_id, stack_rank: 2, action: 'update' }
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving task5 b/w task2 and task3 (blocked and blocked)
        task1 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task5 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task5.display_id, stack_rank: 3, action: 'update' }
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 5}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving task4 b/w task1 and task2 (completed and completed)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task4.display_id, stack_rank: 2, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all
      end

      it 'input stackrank value as predecessor stackrank' do
        ticket_obj = ticket
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

        # merging task2 and task1(completed and non blocked)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task2.display_id, stack_rank: 1, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # merging task4 and task3 (blocked and blocked)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task4.display_id, stack_rank: 3, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # merging task2 and task3 (non blocked and blocked)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task3.display_id, stack_rank: 2, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # merging to duplicate stack ranks
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = Task::TaskCreateService.call(task_params: { title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task4.display_id, stack_rank: 2, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all
      end

      it 'input stackrank value as successor stackrank' do
        ticket_obj = ticket
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

        # swapping task2 and task1(completed and non blocked)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task1.display_id, stack_rank: 2, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # swapping task4 and task3 (blocked and blocked)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task3.display_id, stack_rank: 4, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # swapping task2 and task3 (non blocked and blocked)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task2.display_id, stack_rank: 3, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # swaping duplicate stack ranks
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = Task::TaskCreateService.call(task_params: { title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task1.display_id, stack_rank: 2, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 1},
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all
      end

      it 'input stackrank value as duplicate stack rank' do
        ticket_obj = ticket
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

        # moving task2 b/w tas4 and task5
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = Task::TaskCreateService.call(task_params: { title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task5 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task6 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

        params_hash = { id: task2.display_id, stack_rank: 4, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4},
          {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 5},
          {id: task6.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 5}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving task6 b/w tas1 and task2
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = Task::TaskCreateService.call(task_params: { title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task5 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task6 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

        params_hash = { id: task6.display_id, stack_rank: 2, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task6.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4},
          {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 5}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all
      end

      it 'input stack rank to bottom' do
        ticket_obj = ticket
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])

        # moving completed to bottom
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task1.display_id, stack_rank: 4, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving task2 to bottom
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task2.display_id, stack_rank: 4, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving task1 to bottom(bottom - duplicate stack rank)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

        params_hash = { id: task1.display_id, stack_rank: 3, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving task3 to bottom(bottom - duplicate stack rank)
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

        params_hash = { id: task3.display_id, stack_rank: 4, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving blocked task to bottom
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = Task::TaskCreateService.call(task_params: { title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item
        task4 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task5 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task6 = Task::TaskCreateService.call(task_params: { title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id }, skip_validation: true, parent_obj: ticket_obj, options: { total_tasks: ticket_obj.itil_tasks.count }).item

        params_hash = { id: task5.display_id, stack_rank: 5, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 3},
          {id: task6.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4},
          {id: task5.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 5}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all

        # moving task3 to bottom
        task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task2 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task3 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
        task4 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

        params_hash = { id: task3.display_id, stack_rank: 4, action: 'update'}
        put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 3},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4}
        ]
        validate_task_response(response, expected_pattern)
        ticket_obj.reload.itil_tasks.destroy_all
      end
    end

    context 'Task sequencing - Public API crud' do

      before_all do
        @account.reload
        form.destroy if form
        task_fields = FormService::ItTaskFields.get_default_fields
        task_fields.detect { |field|  field[:name] == 'status' }[:choices] = ticket_task_statuses
        task_form = @account.safe_send('build_ticket_task_form', name: 'Ticket Task Form', fields: task_fields)
        task_form.save!
        @account.reload
        @account.clear_task_fields_from_cache(:ticket)
      end

      before(:each) do
        stub_public_api
      end

      it 'should have stack_rank key in task response when ember ticket show is enabled' do
        task_obj = task
        get :show, controller_params(id: task_obj.display_id, ticket_id: ticket_display_id(task_obj), type: 'helpdesk_tickets')
        assert_response(200)
        task_response = JSON.parse(response.body)['task']
        expect(task_response.key?('stack_rank')).to eq(true)
      end

      it 'should throw validation while updating stack rank' do
        task_obj = task
        params_hash = update_ticket_task_params.merge(stack_rank: 3)
        put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params_hash)
        assert_response(400)
        errors = JSON.parse(@response.body)['errors'][0]
        expect(errors['field']).to eq('stack_rank')
        expect(errors['code']).to eql('invalid_field')
        expect(errors['message']).to eql('Unexpected/invalid field in request')
      end

      context 'Task limits' do
        it 'should not able to create more than 100 tasks when flag is enabled' do
          ticket_obj = ticket
          100.times do
            create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
          end
          params = create_task_params({ status: 2 })
          post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params)
          assert_response(400)
          errors = JSON.parse(@response.body)['errors'][0]
          expect(errors['field']).to eq('task')
          expect(errors['code']).to eql('invalid_value')
          expect(errors['message']).to eql('Task creation failed, limit of 100 tasks per ticket exceeded')
        end
      end

      context 'Finish to Start Dependency Disabled' do

        it 'should always create the task at end' do
          ticket_obj = ticket
          task1 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params = create_task_params({ status: 11 })
          post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params)
          assert_response(201)
          result = JSON.parse(response.body)
          expect(result['task']['stack_rank']).to eq(3)
          expect(result['task']['status']).to eq(11)
        end

        it 'should not update dependent tasks status during status update' do
          ticket_obj = ticket
          task1 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = update_ticket_task_params.merge(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
          put :update, construct_params({ id: task1.display_id, type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)
          result = parse_response(@response.body)
          expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
          expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
        end

        it 'should update successor stack rank during task delete' do
          ticket_obj = ticket
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          put :destroy, construct_params({ id: task2.display_id, type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id })
          assert_response(204)
          expect([task3.reload.status, task3.stack_rank]).to eq([Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], 2])
          expect([task4.reload.status, task4.stack_rank]).to eq([Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], 3])
        end
      end

      context 'Finish to Start Dependency Enabled' do

        it 'should always create the task at end' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
          task1 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params = create_task_params({ status: 11 })
          post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params)
          assert_response(201)
          result = JSON.parse(response.body)
          expect(result['task']['stack_rank']).to eq(3)
          expect(result['task']['status']).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
        end

        it 'should update dependent tasks status during status update' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
          task1 = create_ticket_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          params_hash = update_ticket_task_params.merge(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
          put :update, construct_params({ id: task1.display_id, type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)
          assert_response(200)
          result = parse_response(@response.body)
          expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
          expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
        end

        it 'should update successor stack rank and status during task delete' do
          ticket_obj = ticket
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
          task1 = create_ticket_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task2 = create_ticket_task( title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task3 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)
          task4 = create_ticket_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Helpdesk::Ticket', ticket_id: ticket_obj.id, skip_validation: true)

          put :destroy, construct_params({ id: task2.display_id, type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id })
          assert_response(204)
          expect([task3.reload.status, task3.stack_rank]).to eq([Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], 2])
          expect([task4.reload.status, task4.stack_rank]).to eq([Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], 3])
        end
      end

      after do
        @account.ola_policies.destroy_all
      end
    end

    context 'Task sequencing - email notifications' do

      before_all do
        @account.reload

        # enable task custom status modification notification
        email_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotification::TASK_STATUS_MODIFICATION)
        email_notification.agent_notification = true
        email_notification.save!

        # enable ticket task dependency modification notificatoin
        email_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::TICKET_TASK_DEPENDENCY_MODIFICATION)
        email_notification.agent_notification = true
        email_notification.save!
      end

      before(:each) do
        stub_private_api
      end

      it 'should send task notification for unresolved status update' do
        allow_any_instance_of(Itil::ItTask).to receive(:notify_agent_enabled?).and_return(true)
        task_obj = create_ticket_task(ticket_id: ticket.id)
        task_obj.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]
        task_obj.send(:notification_for_task_modification)
      end

      it 'should send task notification for completed status update' do
        allow_any_instance_of(Itil::ItTask).to receive(:notify_agent_enabled?).and_return(true)
        task_obj = create_ticket_task(ticket_id: ticket.id)
        task_obj.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
        task_obj.send(:notification_for_task_modification)
      end

      it 'should not send task notification for completed status update when notification is toggled off' do
        allow_any_instance_of(Itil::ItTask).to receive(:notify_agent_enabled?).and_return(false)
        task_obj = create_ticket_task(ticket_id: ticket.id)
        task_obj.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
        task_obj.send(:notification_for_task_modification)
      end

      it 'should not send dependency type modification notification for ticket without agent' do
        ticket_obj = ticket
        create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency])
        create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
        put :update_dependency, construct_params(ticket_id: ticket_obj.display_id, type: 'helpdesk_tickets', dependency_type: 1, retain_completed_tasks: false)
        assert_response(200)
        expect(ticket_obj.task_dependency).to be_present
        expect(ticket_obj.task_dependency.finish_to_start_dependency?).to eq(true)
      end

      it 'should send dependency type modification notification for ticket with agent' do
        Sidekiq::Testing.inline! do
          ticket_obj = create_ticket({responder_id: @agent.id})
          create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
          create_task_dependency(ticket_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency])
          put :update_dependency, construct_params(ticket_id: ticket_obj.display_id, type: 'helpdesk_tickets', dependency_type: 1, retain_completed_tasks: false)
          assert_response(200)
          expect(ticket_obj.task_dependency).to be_present
          expect(ticket_obj.task_dependency.finish_to_start_dependency?).to eq(true)
        end
      end

      [0, nil].each do |man_ola_val|
        it "should check whether manual_ola being #{man_ola_val} gets pickup for task inside parent" do
          task_obj = task
          create_ola_policy(parent_entity: (OlaPoliciesTestHelper::TICKET), conditions: ({ any: ([{ evaluate_on: 'ticket_task_form', name: 'title', operator: 'is', value: task_obj.title }]) }), workspace_id: global_workspace.display_id)
          Sidekiq::Testing.inline! do
            task_obj.manual_ola = man_ola_val
            task_obj.save
            taskable_id = task_obj.taskable_id
            taskable_type = task_obj.taskable_type
            allow_any_instance_of(Itil::ItTask).to receive(:set_ola_policy).and_return(true)
            allow_any_instance_of(Itil::ItTask).to receive(:save!).and_return(true)
            SidekiqWorker.enqueue(Itil::TaskUpdatesForOla, { taskable_id: taskable_id, taskable_type: taskable_type })
          end
        end
      end
    end

    after do
      delete_custom_fields
      @account.ola_policies.destroy_all
    end

    context 'with itil_modules feature' do
      it 'create_ticket_tasks' do
        params = {title: Faker::Lorem.name, description: Faker::Lorem.paragraph}
        allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: create_ticket.display_id }, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        result = parse_response(@response.body)
        assert_equal(result['task']['status'], 1)
        assert_equal(result['task']['title'], params[:title])
        assert_equal(result['task']['description'], params[:description])
      end

      it 'update_ticket_tasks' do
        task_obj = task
        params_hash = {description: Faker::Lorem.paragraph}
        allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: task_obj.taskable.display_id }, params_hash)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        result = parse_response(@response.body)
        assert_equal(result['task']['description'], params_hash[:description])
      end

      it 'destroy_ticket_tasks' do
        task_obj = task
        allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        task_obj.update(deleted: false)
        delete :destroy, construct_params(type: 'helpdesk_tickets', ticket_id: task_obj.taskable.display_id, id: task_obj.display_id)
        expect(response).to have_http_status(204)
        expect(Account.current.itil_tasks).to_not include(task_obj.id)
        assert_equal(@response.body, '')
      end
    end

    context 'without itil_modules feature' do
      it 'create_ticket_tasks' do
        allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        params = {title: Faker::Lorem.name, description: Faker::Lorem.paragraph}
        post :create, construct_params({ type: 'helpdesk_tickets', ticket_id: create_ticket.display_id }, params)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'update_ticket_tasks' do
        task_obj = task
        allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        put :update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: task_obj.taskable.display_id, description: Faker::Lorem.paragraph })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'destroy_ticket_tasks' do
        task_obj = task
        allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        delete :destroy, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: task_obj.taskable.display_id })
        expect(Account.current.itil_tasks).to_not include(task_obj.id)
        expect(response).to have_http_status(204)
      end
    end

    context 'test msp scenarios', account_mode: :msp do
      let(:agent1) { add_test_agent }

      # it 'testing msp create task for msp mode' do
      #   begin
      #     stub_public_api
      #     params = create_task_params
      #     params[:workspace_id] = workspace_display_id
      #     ticket = create_ticket(workspace_id: workspace_display_id)
      #     post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
      #     assert_response(201)
      #     actual_response = parse_response(@response.body)
      #     expect(workspace_display_id).to(eq(actual_response['task']['workspace_id']))
      #   ensure
      #     ticket&.destroy
      #   end
      # end

      it 'testing msp create task for msp mode with different client than parent' do
        begin
          stub_public_api
          params = create_task_params
          params[:workspace_id] = 999999
          ticket = create_ticket(workspace_id: workspace_display_id)
          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
          assert_response(400)
          expect(parsed_response.dig('errors', 0, 'message')).to be_eql('Task must belong to the same client (workspace_id) as the ticket')
        ensure
          ticket&.destroy
        end
      end

      it 'testing msp create task for msp mode with same client of parent' do
        begin
          stub_public_api
          params = create_task_params
          params[:workspace_id] = workspace_display_id
          ticket = create_ticket(workspace_id: workspace_display_id)
          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
          assert_response(201)
        ensure
          ticket&.destroy
        end
      end

      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        let(:role) { create_role(privilege_list: %w[manage_ticket_tasks]) }
        let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        let(:client) { create_client }
        let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
        let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
        let(:ticket) { create_ticket({workspace_id: client.display_id}) }
        let(:group_id) { nil }
        let(:workspace_info) { [] }
        before do
          login_as(user)
        end

        describe 'POST #create' do
          let(:params) { create_task_params({workspace_id: client.display_id}) }
          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:workspace_info) do
                  [
                    {
                      workspace_id: global_workspace_id,
                      observer_of: [],
                      member_of: [group_id],
                      roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group_id }]
                    }
                  ]
                end

                it 'renders access denied' do
                  post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end

              context 'when ticket is not assigned to the user' do
                let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

                it 'renders access denied' do
                  post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'renders access denied' do
                  post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'renders access denied' do
                  post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end

              context 'when responder is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

                it 'renders access denied' do
                  post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'renders access denied' do
                  post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end
          end

          context "when user has access only to the ticket's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'renders access denied' do
                  post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end

              context 'when responder is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

                it 'renders access denied' do
                  post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'creates a task' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:created)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'renders access denied' do
                  post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                  expect(response).to have_http_status(:forbidden)
                end
              end
            end
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'renders access denied' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:forbidden)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'renders access denied' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:forbidden)
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

              it 'renders access denied' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:forbidden)
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'renders access denied' do
                post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
                expect(response).to have_http_status(:forbidden)
              end
            end
          end
        end

        describe 'PUT #update' do
          let(:params) do
            {
              status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]
            }
          end

          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end

              context 'when group is not assigned to the task' do
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: user.id) }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end

              context 'when responder is not assigned to the task' do
                let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: nil) }

                it 'renders access denied' do
                  put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end

              context 'when group is not assigned to the task' do
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end

              context 'when group is not assigned to the task' do
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: user.id) }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end

              context 'when responder is not assigned to the task' do
                let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: nil) }

                it 'renders access denied' do
                  put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end

              context 'when group is not assigned to the task' do
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context "when user has access only to the task's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end

              context 'when group is not assigned to the task' do
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: user.id) }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end

              context 'when responder is not assigned to the task' do
                let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: nil) }

                it 'renders access denied' do
                  put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:ok)
                expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
              end

              context 'when group is not assigned to the task' do
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'renders access denied' do
                put :update, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params)[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

          end
        end

        describe 'DELETE #destroy' do
          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'destroys the task' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:no_content)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'destroys the task' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:no_content)
              end

              context 'when group is not assigned to the task' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }
              let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: user.id) }

              it 'destroys the task' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:no_content)
              end

              context 'when responder is not assigned to the task' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: nil) }

                it 'renders access denied' do
                  delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'destroys the task' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:no_content)
              end

              context 'when group is not assigned to the task' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'destroys the task' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:no_content)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'destroys the task' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:no_content)
              end

              context 'when group is not assigned to the task' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }
              let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: user.id) }

              it 'destroys the task' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:no_content)
              end

              context 'when responder is not assigned to the task' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: nil) }

                it 'renders access denied' do
                  delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'destroys the task' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:no_content)
              end

              context 'when group is not assigned to the task' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context "when user has access only to the task's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'destroys the task' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:no_content)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'destroys the task' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:no_content)
              end

              context 'when group is not assigned to the task' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: user.id) }

              it 'renders access denied' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end

              context 'when responder is not assigned to the task' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: nil) }

                it 'renders access denied' do
                  delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'renders access denied' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end

              context 'when group is not assigned to the task' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:task) { create_ticket_task(ticket_id: ticket.id) }

                it 'renders access denied' do
                  delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'renders access denied' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'renders access denied' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }
              let(:task) { create_ticket_task(ticket_id: ticket.id) }

              before do
                # updating this separately since `create_ticket_task` runs the validations and we need to bypass them for this test
                task.update(owner_id: user.id)
              end

              it 'renders access denied' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
              let(:group_id) { group.id }

              it 'renders access denied' do
                delete :destroy, params: construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket.display_id })[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end
            end
          end
        end

        describe 'PUT #update_tasks' do
          let(:role) { create_role(privilege_list: %w[manage_ticket_tasks reorder_ticket_tasks]) }
          let!(:task1) { create_ticket_task(ticket_id: ticket.id, group_id: group_id, owner_id: owner_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1) }
          let!(:task2) { create_ticket_task(ticket_id: ticket.id, group_id: group_id, owner_id: owner_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 2) }
          let!(:task3) { create_ticket_task(ticket_id: ticket.id, group_id: group_id, owner_id: owner_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 3) }
          let!(:task4) { create_ticket_task(ticket_id: ticket.id, group_id: group_id, owner_id: owner_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 4) }
          let(:params_hash) { { id: task1.display_id, reorder_params: reorder_params(task3, task4), action: 'update'} }
          let(:group_id) { nil }
          let(:owner_id) { nil }

          context 'when user has access all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end

              context 'when group is not assigned to the task' do
                let(:group_id) { nil }

                it 'renders access denied' do
                  put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:owner_id) { user.id }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end

              context 'when owner is not assigned to the task' do
                let(:owner_id) { nil }

                it 'renders access denied' do
                  put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end

              context 'when group is not assigned to the task' do
                let(:group_id) { nil }

                it 'renders access denied' do
                  put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end

              context 'when group is not assigned to the task' do
                let(:group_id) { nil }

                it 'renders access denied' do
                  put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:owner_id) { user.id }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end

              context 'when owner is not assigned to the task' do
                let(:owner_id) { nil }

                it 'renders access denied' do
                  put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end

              context 'when group is not assigned to the task' do
                let(:group_id) { nil }

                it 'renders access denied' do
                  put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context "when user has access only to the task's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end

              context 'when group is not assigned to the task' do
                let(:group_id) { nil }

                it 'renders access denied' do
                  put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:owner_id) { user.id }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end

              context 'when owner is not assigned to the task' do
                let(:owner_id) { nil }

                it 'renders access denied' do
                  put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:group_id) { group.id }

              it 'updates the task status' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task2.reload.stack_rank).to eq(1)
                expect(task3.reload.stack_rank).to eq(2)
                expect(task1.reload.stack_rank).to eq(3)
                expect(task4.reload.stack_rank).to eq(4)
              end

              context 'when group is not assigned to the task' do
                let(:group_id) { nil }

                it 'renders access denied' do
                  put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                  expect(response).to have_http_status(:forbidden)
                  expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'renders access denied' do
                put :update_tasks, params: construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params_hash)[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

          end
        end

        describe 'PUT #update_dependency' do
          let(:role) { create_role(privilege_list: %w[manage_ticket_tasks edit_ticket_tasks_dependency]) }
          let!(:task1) { create_ticket_task(ticket_id: ticket.id, group_id: group_id, owner_id: owner_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]) }
          let!(:task2) { create_ticket_task(ticket_id: ticket.id, group_id: group_id, owner_id: owner_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]) }
          let!(:task3) { create_ticket_task(ticket_id: ticket.id, group_id: group_id, owner_id: owner_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]) }
          let!(:task4) { create_ticket_task(ticket_id: ticket.id, group_id: group_id, owner_id: owner_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]) }
          let(:params_hash) do
            {
              ticket_id: ticket.display_id,
              type: 'helpdesk_tickets',
              dependency_type: Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start],
              retain_completed_tasks: true
            }
          end
          let(:group_id) { nil }
          let(:owner_id) { nil }

          context 'when user has access all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:group_id) { group.id }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end

            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:owner_id) { user.id }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end

            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:group_id) { group.id }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end

            end
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:group_id) { group.id }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end

            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:owner_id) { user.id }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end

            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:group_id) { group.id }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end

            end
          end

          context "when user has access only to the task's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:group_id) { group.id }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end

            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:owner_id) { user.id }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end

            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:group_id) { group.id }

              it 'updates the task stack rank and status' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:ok)
                expect(task3.reload.stack_rank).to eq(1)
                expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
                expect(task4.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
              end

            end
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'renders access denied' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:group_id) { group.id }

              it 'renders access denied' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:owner_id) { user.id }

              it 'renders access denied' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:group_id) { group.id }

              it 'renders access denied' do
                put :update_dependency, params: construct_params(params_hash)[:params]
                expect(response).to have_http_status(:forbidden)
                expect(response.body).to match_json_expression(request_error_pattern(:access_denied))
              end
            end
          end
        end
      end

      context 'when msp_client_acl is disabled' do
        let(:role) { create_role(privilege_list: %w[manage_ticket_tasks]) }
        let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        let(:client) { create_client }
        let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
        let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
        let(:ticket) { create_ticket({workspace_id: client.display_id}) }
        let(:group_id) { nil }
        let(:workspace_info) { [] }
        before do
          login_as(user)
        end

        let(:user_role_attributes) do
          [
            { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
          ]
        end
        let(:params) { create_task_params({workspace_id: client.display_id}) }

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
          let(:group_id) { group.id }

          it 'creates a task' do
            post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
            expect(response).to have_http_status(:created)
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

          it 'creates a task' do
            post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
            expect(response).to have_http_status(:created)
          end
        end
      end

      context 'task create with flag enabled' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        end

        let(:workspace) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
        let(:new_workspace) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
        let(:ticket) { create_ticket(workspace_id: workspace.display_id) }
        let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
        let(:user_role_attributes) do
          [
            { role_id: agent_data_role1.id, workspace_id: workspace.display_id }
          ]
        end
        let(:user_role_attributes2) do
          [
            { role_id: agent_data_role1.id, workspace_id: new_workspace.display_id }
          ]
        end
        let(:agent_with_workspace) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes }) }
        let(:agent_without_workspace) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes2 }) }

        let(:params) { create_task_params({ workspace_id: workspace.display_id }) }

        it 'should create task when the task owner is part of the client' do
          params[:owner_id] = agent_with_workspace.id
          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
          expect(response).to have_http_status(:created)
        end

        it 'should not create task when the task owner is not part of the client' do
          params[:owner_id] = agent_without_workspace.id
          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket.display_id }, params))
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors'][0]['message']).to eq("Task owner does not have access to the workspace ID - #{workspace.display_id}")
        end
      end
    end

    context 'Task update/create scenario for ITSM account' do
      let(:workspace) { Workspace.primary_workspace }
      let(:workspace2) { create_workspace({ primary: false }) }
      let(:ticket) { create_ticket(workspace_id: workspace.display_id) }
      let(:task) { Itil::ItTask.create(taskable_type: 'Helpdesk::Ticket', taskable_id: ticket.id, account_id: @account.id, title: 'Test task', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], workspace_id: workspace.display_id) }
      let(:agent1) { add_test_agent(@account, { workspace_info: [{ workspace_id: workspace2.display_id }]}) }

      it 'should return validation error when owner_id is invalid (owner does not exist)' do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        params_hash = update_ticket_task_params.merge(owner_id: 999_999_999)
        put :update, construct_params({ id: task.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task) }, params_hash)
        expect(response).to have_http_status(:bad_request)
        expect(task.reload.owner_id).to eq(nil)
        expect(parsed_response['errors'][0]['message']).to eq(I18n.t('itil.change.tasks.invalid_agent'))
      end
    end

    describe '#update_tasks' do
      context 'when TaskActionService returns success' do
        it 'calls render_tasks when result.success is true' do
          ticket_obj = ticket
          task_obj = create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id)
          params_hash = { id: task_obj.display_id, action: 'update', title: 'Updated Title' }

          success_result = double('Result', success: true, item: task_obj)
          allow(Task::TaskActionService).to receive(:call).and_return(success_result)
          allow(controller).to receive(:render_tasks)
          allow(controller).to receive(:handle_task_errors)

          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)

          expect(controller).to have_received(:render_tasks)
          expect(controller).not_to have_received(:handle_task_errors)
        end
      end

      context 'when TaskActionService returns failure' do
        it 'calls handle_task_errors when result.success is false' do
          ticket_obj = ticket
          task_obj = create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id)
          params_hash = { id: task_obj.display_id, action: 'update', title: 'Updated Title' }

          failed_result = double('Result', success: false, errors: ['Validation failed'])
          allow(Task::TaskActionService).to receive(:call).and_return(failed_result)
          allow(controller).to receive(:render_tasks)
          allow(controller).to receive(:handle_task_errors)

          put :update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params_hash)

          expect(controller).to have_received(:handle_task_errors).with(failed_result)
          expect(controller).not_to have_received(:render_tasks)
        end
      end
    end

    describe '#update_dependency' do
      context 'when update_dependent_tasks returns success' do
        it 'calls render_tasks when result.success is true' do
          ticket_obj = ticket
          success_result = double('Result', success: true)
          allow(controller).to receive(:save_task_dependency_setting).and_return(double('TaskDependency'))
          allow(controller).to receive(:update_dependent_tasks).and_return(success_result)
          allow(controller).to receive(:render_tasks)
          allow(controller).to receive(:handle_task_errors)
          put :update_dependency, construct_params(ticket_id: ticket_obj.display_id, type: 'helpdesk_tickets', dependency_type: 1)
          expect(controller).to have_received(:render_tasks)
          expect(controller).not_to have_received(:handle_task_errors)
        end
      end

      context 'when update_dependent_tasks returns failure' do
        it 'calls handle_task_errors when result.success is false' do
          ticket_obj = ticket
          failed_result = double('Result', success: false, errors: ['Dependency update failed'])
          allow(controller).to receive(:save_task_dependency_setting).and_return(double('TaskDependency'))
          allow(controller).to receive(:update_dependent_tasks).and_return(failed_result)
          allow(controller).to receive(:render_tasks)
          allow(controller).to receive(:handle_task_errors)
          put :update_dependency, construct_params(ticket_id: ticket_obj.display_id, type: 'helpdesk_tickets', dependency_type: 1)
          expect(controller).to have_received(:handle_task_errors).with(failed_result)
          expect(controller).not_to have_received(:render_tasks)
        end
      end
    end

    describe 'Task Field-Level Business Rules' do
      before_all do
        @account.ticket_task_form.reload
        create_custom_fields
        clear_task_custom_field_caches(:ticket)
      end
      context 'when itsm_task_business_rule flag is enabled' do
        before do
          Account.current.enable_itsm_task_business_rule!
          @ticket_obj = create_ticket
          @workspace = @ticket_obj.workspace || Workspace.find_by(display_id: Workspace.primary_workspace_display_id)
          stub_private_api
          @agent.make_current
          allow_any_instance_of(Account).to receive(:itsm_task_business_rule?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
          cleanup_business_rules
        end

        let(:ticket_obj) { @ticket_obj }
        let(:test_group) { @test_group ||= create_group_with_agents(@account, agent_list: [@agent.id]) }

        def custom_field_for(api_field_name)
          field_name_map = {
            custom_dropdown: 'cf_custom_dropdown',
            custom_text: 'cf_custom_text',
            custom_paragraph: 'cf_custom_paragraph',
            custom_number: 'cf_custom_number',
            custom_date: 'cf_custom_date',
            custom_decimal: 'cf_custom_decimal',
            custom_checkbox: 'cf_custom_checkbox'
          }
          field_name = field_name_map[api_field_name.to_sym] || "cf_#{api_field_name.to_s}"
          field = account.task_fields_from_cache(:ticket).find { |f| f.name == field_name }
          raise("Custom field #{api_field_name} (name: #{field_name}) not found in form") unless field
          field
        end

        def api_field_name_for_params(field_type)
          (field_type == 'custom_dropdown') ? :dropdown : field_type.to_sym
        end

        def field_display_name(field_name)
          field_name_map = {
            'title' => 'Title',
            'description' => 'Note',
            'due_date' => 'Due Date',
            'planned_start_date' => 'Planned Start Date',
            'planned_end_date' => 'Planned End Date',
            'planned_effort' => 'Planned Effort',
            'owner_id' => 'Assign To',
            'group_id' => 'Group',
            'notify_before' => 'Notify Before'
          }
          field_name_map[field_name.to_s] || field_name.to_s.humanize
        end

        def field_type_to_symbol_map
          {
            'custom_text' => :string,
            'custom_paragraph' => :text,
            'custom_number' => :bigint,
            'custom_date' => :date,
            'custom_decimal' => :decimal,
            'custom_checkbox' => :boolean,
            'custom_dropdown' => :dropdown
          }
        end

        def field_type_to_name_map
          {
            'custom_text' => 'cf_custom_string',
            'custom_paragraph' => 'cf_custom_text',
            'custom_number' => 'cf_custom_bigint',
            'custom_date' => 'cf_custom_date',
            'custom_decimal' => 'cf_custom_decimal',
            'custom_checkbox' => 'cf_custom_boolean',
            'custom_dropdown' => 'cf_dropdown'
          }
        end

        def setup_mandatory_custom_field_for_hide_test(field_type)
          delete_custom_fields
          @account.reload
          @account.ticket_task_form&.reload
          clear_task_custom_field_caches(:ticket)
          create_custom_field(field_type_to_symbol_map[field_type] || :string, field_options: { required_for_create: true })
          clear_task_custom_field_caches(:ticket)
          OpenStruct.new(name: field_type_to_name_map[field_type] || "cf_#{field_type}")
        end

        def self.custom_field_configs
          [
            { type: :string, name: 'cf_custom_string' },
            { type: :text, name: 'cf_custom_text' },
            { type: :bigint, name: 'cf_custom_bigint' },
            { type: :date, name: 'cf_custom_date' },
            { type: :decimal, name: 'cf_custom_decimal' },
            { type: :boolean, name: 'cf_custom_boolean' },
            { type: :dropdown, name: 'cf_dropdown' }
          ]
        end

        context 'Business Rule - Task Update' do

          context '#hide' do
            context '#default fields' do
              # planned_start_date planned_end_date planned_effortdoesnt have mandatory validations handled existingly
              %w[description owner_id group_id notify_before].each do |field_name|
                let(:update_task_obj) do
                  @update_task_obj = create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
                end

                let(:field) { form.default_fields.find { |f| f.name == field_name } }

                before_all do
                  field = form.default_fields.find { |f| f.name == field_name }
                  field_options = field.field_options.dup
                  field_options[:required_for_closure] = 'true'
                  form.update_field(field.id, { field_options: field_options })
                  create_task_business_rule_with_default_fields('ticket',
                    name: "Hide #{field_name} for Update",
                    form_type: BusinessRules::Constants::FORM_TYPE[:edit_form],
                    rule_data: {
                      condition_data: { all: [{ name: 'status', operator: 'is', value: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open].to_s, evaluate_on: 'ticket_task' }] },
                      action_data: { action: [{ name: [field_name], property: 'hide' }] }
                    }
                  )
                end

                after(:all) do
                  field = form.default_fields.find { |f| f.name == field_name }
                  field_options = field.field_options.dup
                  field_options[:required_for_closure] = 'false'
                  form.update_field(field.id, { field_options: field_options })
                end

                it "throws 400 when mandatory field #{field_name} is hidden via business rule but not included in br_validation_excludes" do
                  update_params = task_params_with_all_default_fields(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
                  update_params[field_name.to_sym] = nil
                  put :update, construct_params({ id: update_task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(update_task_obj) }, update_params)
                  assert_response(400)
                  response_body = JSON.parse(response.body)
                  response_hash = response_body.is_a?(Array) ? response_body.first : response_body
                  expect(response_hash).to have_key('errors')
                end

                it "should not throw 400 when mandatory field #{field_name} is hidden via business rule and br_validation_excludes is passed" do
                  update_params = task_params_with_all_default_fields(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
                  update_params[field_name.to_sym] = nil
                  hidden_hsh = { hidden: [field_name].to_json }
                  token = JWT.encode(hidden_hsh, '')
                  update_params['br_validation_excludes'] = token
                  put :update, construct_params({ id: update_task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(update_task_obj) }, update_params)
                  assert_response(200)
                  result = JSON.parse(response.body)
                  expect(result['task']).to be_present
                end
              end
            end

          end

        end

      end
    end

    context 'Task Business Rules' do
      describe 'Parent Business Rules Validation' do
        context 'when itsm_task_business_rule flag is enabled' do
          before do
            setup
            ensure_business_rules_enabled
            Account.current.enable_itsm_task_business_rule!
            @agent.make_current
            @ticket_obj = create_ticket
          end

          after do
            Account.current.business_rules.destroy_all
          end

          context 'when business rule restricts add_task' do
            let(:ticket_obj) { @ticket_obj }

            before do
              create_business_rule(
                module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
                form_type: BusinessRules::Constants::FORM_TYPE[:both],
                user_type: BusinessRules::Constants::USER_TYPE[:agent],
                rule_type: BusinessRules::Constants::RULE_TYPE[:both],
                rule_data: {
                  action_data: {
                    action: [{ name: [BusinessRules::Constants::ADD_TASK], property: 'disable' }]
                  },
                  condition_data: { all: nil }
                },
                workspace_id: ticket_obj.workspace_id,
                state: BusinessRules::Constants::STATE[:active]
              )
            end

            it 'should prevent task creation via API' do
              params = { title: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open] }
              post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params))
              assert_response(400)
              response_body = parse_response(@response.body)
              expect(response_body['errors']).to be_present
              error = response_body['errors'].first
              expect(error['field']).to eq('business_rules')
              expect(error['message']).to eq("Business Rules Violated - task can't be added")
            end
          end

          context 'when business rule restricts edit_task' do
            let(:ticket_obj) { @ticket_obj }
            let(:task_obj) { create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id) }

            before do
              create_business_rule(
                module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
                form_type: BusinessRules::Constants::FORM_TYPE[:both],
                user_type: BusinessRules::Constants::USER_TYPE[:agent],
                rule_type: BusinessRules::Constants::RULE_TYPE[:both],
                rule_data: {
                  action_data: {
                    action: [{ name: [BusinessRules::Constants::EDIT_TASK], property: 'disable' }]
                  },
                  condition_data: { all: nil }
                },
                workspace_id: ticket_obj.workspace_id,
                state: BusinessRules::Constants::STATE[:active]
              )
            end

            it 'should prevent task update via API' do
              params = { description: Faker::Lorem.paragraph }
              put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
              assert_response(400)
              response_body = parse_response(@response.body)
              expect(response_body['errors']).to be_present
              error = response_body['errors'].first
              expect(error['field']).to eq('business_rules')
              expect(error['message']).to eq("Business Rules Violated - task can't be updated")
            end

            it 'should prevent task reorder via update_tasks API' do
              params = { id: task_obj.display_id, action: 'update', stack_rank: 1 }
              put(:update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
              assert_response(400)
              response_body = parse_response(@response.body)
              expect(response_body['errors']).to be_present
              error = response_body['errors'].first
              expect(error['field']).to eq('business_rules')
              expect(error['message']).to eq("Business Rules Violated - task can't be updated")
            end
          end

          context 'when business rule restricts delete_task' do
            let(:ticket_obj) { @ticket_obj }
            let(:task_obj) { create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id) }

            before do
              task_obj.update(deleted: false)
              create_business_rule(
                module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
                form_type: BusinessRules::Constants::FORM_TYPE[:both],
                user_type: BusinessRules::Constants::USER_TYPE[:agent],
                rule_type: BusinessRules::Constants::RULE_TYPE[:both],
                rule_data: {
                  action_data: {
                    action: [{ name: [BusinessRules::Constants::DELETE_TASK], property: 'disable' }]
                  },
                  condition_data: { all: nil }
                },
                workspace_id: ticket_obj.workspace_id,
                state: BusinessRules::Constants::STATE[:active]
              )
            end

            it 'should prevent task deletion via API' do
              delete(:destroy, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj), id: task_obj.display_id }))
              assert_response(400)
              response_body = parse_response(@response.body)
              expect(response_body['errors']).to be_present
              error = response_body['errors'].first
              expect(error['field']).to eq('business_rules')
              expect(error['message']).to eq("Business Rules Violated - task can't be deleted")
            end
          end

          context 'when business rule allows task actions' do
            let(:ticket_obj) { @ticket_obj }
            let(:task_obj) { create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id) }

            before do
              create_business_rule(
                module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
                form_type: BusinessRules::Constants::FORM_TYPE[:both],
                user_type: BusinessRules::Constants::USER_TYPE[:agent],
                rule_type: BusinessRules::Constants::RULE_TYPE[:both],
                rule_data: {
                  action_data: {
                    action: [
                      { name: [BusinessRules::Constants::ADD_TASK], property: 'show' },
                      { name: [BusinessRules::Constants::EDIT_TASK], property: 'show' },
                      { name: [BusinessRules::Constants::DELETE_TASK], property: 'show' }
                    ]
                  },
                  condition_data: { all: nil }
                },
                workspace_id: ticket_obj.workspace_id,
                state: BusinessRules::Constants::STATE[:active]
              )
            end

            it 'should allow task creation via API' do
              params = { title: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open] }
              post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params))
              assert_response(201)
            end

            it 'should allow task update via API' do
              params = { description: Faker::Lorem.paragraph }
              put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
              assert_response(200)
            end

            it 'should allow task deletion via API' do
              task_obj.update(deleted: false)
              delete(:destroy, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj), id: task_obj.display_id }))
              assert_response(204)
            end
          end
        end

        context 'when itsm_task_business_rule flag is disabled' do
          before do
            setup
            allow(Account.current).to receive(:itsm_task_business_rule?).and_return(false)
            @agent.make_current
            @ticket_obj = create_ticket
          end

          let(:ticket_obj) { @ticket_obj }
          let(:task_obj) { create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id) }

          it 'should allow task creation without BR validation' do
            params = { title: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open] }
            post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params))
            assert_response(201)
          end

          it 'should allow task update without BR validation' do
            params = { description: Faker::Lorem.paragraph }
            put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
            assert_response(200)
          end

          it 'should allow task deletion without BR validation' do
            task_obj.update(deleted: false)
            delete(:destroy, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj), id: task_obj.display_id }))
            assert_response(204)
          end
        end
      end

    end

    private

    def stub_ola_policy
      allow_any_instance_of(Account).to receive(:ola_policy_enabled?).and_return(true)
    end
    def ticket_display_id(task_obj)
      ticket_obj = @account.tickets.find_by(:id => task_obj.taskable_id)
      ticket_obj.display_id
    end
    def create_custom_fields
      delete_custom_fields
      create_custom_field(:string, {column_name: 'gf_blob01', name: 'cf_custom_text' })
      create_custom_field(:text, { column_name: 'gf_blob15', name: 'cf_custom_paragraph' })
      create_custom_field(:bigint, { column_name: 'gf_bigint01', name: 'cf_custom_number' })
      create_custom_field(:date, { column_name: 'gf_date01', name: 'cf_custom_date' })
      create_custom_field(:decimal, { column_name: 'gf_decimal01', name: 'cf_custom_decimal' })
      create_custom_field(:boolean, { column_name: 'gf_boolean01', name: 'cf_custom_checkbox' })
      create_custom_field(:dropdown, { column_name: 'gf_number01', name: 'cf_custom_dropdown', choices: [{ id: '1', position: 1, value: 'Option 1' }, { id: '2', position: 2, value: 'Option 2' }] })
    end
    def form
      @account.ticket_task_form
    end
    def task_form_setup
      form.destroy if form
      task_form = Account.current.safe_send("build_ticket_task_form", :name => "Ticket Task Form", :fields => FormService::ItTaskFields.get_default_fields)
      task_form.save!
    end
    def field_class
      Itil::ItTaskFormField
    end
    def create_google_calendar_resource(task)
      application = Integrations::Application.find_by(:name => (Itil::ItTask::GOOGLE_CALENDAR_APP_NAME))
      google_calendar_app = create_google_calendar_installation(application)
      resource = FactoryBot.build(:integrated_resource, installed_application_id: google_calendar_app.id, account_id: Account.current.id, remote_integratable_id: 37707917, local_integratable_id: task.id, local_integratable_type: 'Itil::ItTask')
      resource.save
    end
    def create_google_calendar_installation(application)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      google_calendar_app = FactoryBot.build(:installed_application, 'application_id' => application.id, 'account_id' => Account.current.id)
      google_calendar_app.save
      google_calendar_app
    end
    def delete_google_calendar_installation
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
      application = Integrations::Application.find_by(:name => (Itil::ItTask::GOOGLE_CALENDAR_APP_NAME))
      Account.current.installed_applications.find_by(:application_id => application)&.destroy
    end

    def validate_task_response(response, expected_pattern)
      resultant_tasks = JSON.parse(response.body)['tasks']
      expect(resultant_tasks).not_to be_empty
      resultant_tasks.each_with_index do |task, idx|
        expect(task['id']).to eq(expected_pattern[idx][:id])
        expect(task['status']).to eq(expected_pattern[idx][:status])
        expect(task['stack_rank']).to eq(expected_pattern[idx][:stack_rank])
      end
    end

    def ticket_task_statuses
      [
        { id: 1, value: 'Open',                         position: 1, custom: false, editable: false, choice_options: { ola_timer: true,  deleted: false}},
        { id: 2, value: 'In Progress',                  position: 2, custom: false, editable: false, choice_options: { ola_timer: true,  deleted: false}},
        { id: 3, value: 'Completed',                    position: 3, custom: false, editable: false, choice_options: { ola_timer: false, deleted: false}},
        { id: 4, value: 'Blocked',                      position: 4, custom: false, editable: false, choice_options: { ola_timer: false, deleted: false}},
        { id: 11, value: 'Ola enabled status',          position: 5, custom: true,  editable: true,  choice_options: { ola_timer: true,  deleted: false}},
        { id: 12, value: 'Ola disabled status',         position: 6, custom: true,  editable: true,  choice_options: { ola_timer: false, deleted: false}},
        { id: 13, value: 'Ola enabled deleted status',  position: 7, custom: true,  editable: true,  choice_options: { ola_timer: true,  deleted: true}},
        { id: 14, value: 'Ola disabled deleted status', position: 8, custom: true,  editable: true,  choice_options: { ola_timer: false, deleted: true}}
      ]
    end
    describe 'Task Business Rules Validation', type: :controller do
      context 'when itsm_task_business_rule flag is enabled' do
        before do
          setup
          Account.current.enable_itsm_task_business_rule!
          allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:br_system_action_enabled?).and_return(true)
          @agent.make_current
          @ticket_obj = create_ticket
        end

        after do
          Account.current.business_rules.destroy_all
        end

        context 'when business rule restricts add_task' do
          let(:ticket_obj) { @ticket_obj }

          before do
            create_business_rule(
              module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
              form_type: BusinessRules::Constants::FORM_TYPE[:both],
              user_type: BusinessRules::Constants::USER_TYPE[:agent],
              rule_type: BusinessRules::Constants::RULE_TYPE[:both],
              rule_data: {
                action_data: {
                  action: [{ name: [BusinessRules::Constants::ADD_TASK], property: 'disable' }]
                },
                condition_data: { all: nil }
              },
              workspace_id: ticket_obj.workspace_id,
              state: BusinessRules::Constants::STATE[:active]
            )
          end

          it 'should prevent task creation via API' do
            params = { title: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open] }
            post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params))
            assert_response(400)
            response_body = parse_response(@response.body)
            expect(response_body['errors']).to be_present
            error = response_body['errors'].first
            expect(error['field']).to eq('business_rules')
            expect(error['message']).to eq("Business Rules Violated - task can't be added")
          end
        end

        context 'when business rule restricts edit_task' do
          let(:ticket_obj) { @ticket_obj }
          let(:task_obj) { create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id) }

          before do
            create_business_rule(
              module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
              form_type: BusinessRules::Constants::FORM_TYPE[:both],
              user_type: BusinessRules::Constants::USER_TYPE[:agent],
              rule_type: BusinessRules::Constants::RULE_TYPE[:both],
              rule_data: {
                action_data: {
                  action: [{ name: [BusinessRules::Constants::EDIT_TASK], property: 'disable' }]
                },
                condition_data: { all: nil }
              },
              workspace_id: ticket_obj.workspace_id,
              state: BusinessRules::Constants::STATE[:active]
            )
          end

          it 'should prevent task update via API' do
            params = { description: Faker::Lorem.paragraph }
            put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
            assert_response(400)
            response_body = parse_response(@response.body)
            expect(response_body['errors']).to be_present
            error = response_body['errors'].first
            expect(error['field']).to eq('business_rules')
            expect(error['message']).to eq("Business Rules Violated - task can't be updated")
          end

          it 'should prevent task reorder via update_tasks API' do
            params = { id: task_obj.display_id, action: 'update', stack_rank: 1 }
            put(:update_tasks, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
            assert_response(400)
            response_body = parse_response(@response.body)
            expect(response_body['errors']).to be_present
            error = response_body['errors'].first
            expect(error['field']).to eq('business_rules')
            expect(error['message']).to eq("Business Rules Violated - task can't be updated")
          end
        end

        context 'when business rule restricts delete_task' do
          let(:ticket_obj) { @ticket_obj }
          let(:task_obj) { create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id) }

          before do
            task_obj.update(deleted: false)
            create_business_rule(
              module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
              form_type: BusinessRules::Constants::FORM_TYPE[:both],
              user_type: BusinessRules::Constants::USER_TYPE[:agent],
              rule_type: BusinessRules::Constants::RULE_TYPE[:both],
              rule_data: {
                action_data: {
                  action: [{ name: [BusinessRules::Constants::DELETE_TASK], property: 'disable' }]
                },
                condition_data: { all: nil }
              },
              workspace_id: ticket_obj.workspace_id,
              state: BusinessRules::Constants::STATE[:active]
            )
          end

          it 'should prevent task deletion via API' do
            delete(:destroy, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj), id: task_obj.display_id }))
            assert_response(400)
            response_body = parse_response(@response.body)
            expect(response_body['errors']).to be_present
            error = response_body['errors'].first
            expect(error['field']).to eq('business_rules')
            expect(error['message']).to eq("Business Rules Violated - task can't be deleted")
          end
        end

        context 'when business rule allows task actions' do
          let(:ticket_obj) { @ticket_obj }
          let(:task_obj) { create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id) }

          before do
            create_business_rule(
              module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
              form_type: BusinessRules::Constants::FORM_TYPE[:both],
              user_type: BusinessRules::Constants::USER_TYPE[:agent],
              rule_type: BusinessRules::Constants::RULE_TYPE[:both],
              rule_data: {
                action_data: {
                  action: [
                    { name: [BusinessRules::Constants::ADD_TASK], property: 'show' },
                    { name: [BusinessRules::Constants::EDIT_TASK], property: 'show' },
                    { name: [BusinessRules::Constants::DELETE_TASK], property: 'show' }
                  ]
                },
                condition_data: { all: nil }
              },
              workspace_id: ticket_obj.workspace_id,
              state: BusinessRules::Constants::STATE[:active]
            )
          end

          it 'should allow task creation via API' do
            params = { title: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open] }
            post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params))
            assert_response(201)
          end

          it 'should allow task update via API' do
            params = { description: Faker::Lorem.paragraph }
            put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
            assert_response(200)
          end

          it 'should allow task deletion via API' do
            task_obj.update(deleted: false)
            delete(:destroy, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj), id: task_obj.display_id }))
            assert_response(204)
          end
        end
      end

      context 'when itsm_task_business_rule flag is disabled' do
        before do
          setup
          allow(Account.current).to receive(:itsm_task_business_rule?).and_return(false)
          @agent.make_current
          @ticket_obj = create_ticket
        end

        let(:ticket_obj) { @ticket_obj }
        let(:task_obj) { create_ticket_task(owner_id: @agent.id, ticket_id: ticket_obj.id) }

        it 'should allow task creation without BR validation' do
          params = { title: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open] }
          post(:create, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_obj.display_id }, params))
          assert_response(201)
        end

        it 'should allow task update without BR validation' do
          params = { description: Faker::Lorem.paragraph }
          put(:update, construct_params({ id: task_obj.display_id, type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj) }, params))
          assert_response(200)
        end

        it 'should allow task deletion without BR validation' do
          task_obj.update(deleted: false)
          delete(:destroy, construct_params({ type: 'helpdesk_tickets', ticket_id: ticket_display_id(task_obj), id: task_obj.display_id }))
          assert_response(204)
        end
      end
    end
  end
end
