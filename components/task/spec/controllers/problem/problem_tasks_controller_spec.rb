require_relative("../../spec_helper")
require Rails.root.join('components/problem/spec/helpers/problem/business_rule_test_helper.rb')
require Rails.root.join('components/task/spec/helpers/task/business_rule_test_helper.rb')

module Problem
  RSpec.describe ProblemTasksController, type: :controller, v2_controller: true do
    routes { Task::Engine.routes }

    include(::ProblemTaskTestHelper)
    include(::Itil::ProblemHelper)
    include Itil::ItilModuleHelper
    include BusinessRuleHelper
    include Problem::BusinessRuleTestHelper
    include Task::BusinessRuleTestHelper
    include FormFieldTestHelper
    include GroupHelper

    let(:task) { @task ||= create_task(owner_id: @agent.id, taskable_id: create_problem.id, taskable_type: 'Itil::Problem') }

    before do
      setup
      task
    end
    def wrap_cname(params)
      { :problem_task => params }
    end
    def task
      @task ||= create_problem_task(:owner_id => @agent.id, :problem_id => create_problem.id)
    end
    def update_problem_task_params
      description = Faker::Lorem.paragraph
      params_hash = { :description => description }
      params_hash
    end
    def create_task_params
      params_hash = { :title => Faker::Lorem.name, :description => Faker::Lorem.paragraph }
      params_hash
    end
    def workspace_display_id
      @account.workspaces.primary_workspace.display_id
    end
    def form
      @account.problem_task_form
    end
    def field_class
      Itil::ItTaskFormField
    end
    def task_form_setup
      form.destroy if form
      @account.reload
      task_form = @account.safe_send('build_problem_task_form', name: 'Problem Task Form', fields: FormService::ItTaskFields.get_default_fields)
      task_form.save!
    end

    def problem_display_id(task_obj)
      problem_obj = @account.problems.find_by(id: task_obj.taskable_id)
      problem_obj.display_id
    end

    it("show") do
      task_obj = @task
      get(:show, controller_params(:id => task_obj.display_id, :problem_id => problem_display_id(task_obj), :type => "itil_problems"))
      assert_response(200)
    end
    it("show object not present") do
      get(:show, controller_params(:id => 999, :type => "itil_problems", :problem_id => create_problem.display_id))
      assert_response(404)
    end
    it("create") do
      params = create_task_params
      post(:create, construct_params({ :type => "itil_problems", :problem_id => create_problem.display_id }, params))
      result = parse_response(@response.body)
      assert_response(201)
    end
    it("destroy invalid id") do
      delete(:destroy, construct_params(:type => "itil_problems", :id => "78798", :problem_id => create_problem.display_id))
      assert_response(:missing)
    end
    it("destroy problem task") do
      task_obj = create_problem_task(:owner_id => @agent.id, :problem_id => create_problem.id)
      delete(:destroy, construct_params(:type => "itil_problems", :problem_id => problem_display_id(task_obj), :id => task_obj.display_id))
      assert_response(204)
    end
    it("update empty params") do
      params_hash = {}
      task_obj = @task
      put(:update, construct_params({ :id => task_obj.display_id, :type => "itil_problems", :problem_id => problem_display_id(task_obj) }, params_hash))
      assert_response(400)
    end
    it("update extra params invalid") do
      params_hash = update_problem_task_params.merge(:junk => "test")
      task_obj = @task
      put(:update, construct_params({ :id => task_obj.display_id, :type => "itil_problems", :problem_id => problem_display_id(task_obj) }, params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("junk", :invalid_field)])
    end
    it("create with invalid field") do
      params = { :test123 => "test" }
      post(:create, construct_params({ :problem_id => create_problem.display_id, :type => "itil_problems" }, params))
      assert_response(400)
    end
    it("update with invalid field") do
      params = { :test123 => "test" }
      task_obj = @task
      put(:update, construct_params({ :id => task_obj.display_id, :type => "itil_problems", :problem_id => problem_display_id(task_obj) }, params))
      assert_response(400)
    end
    it("create missing params") do
      post(:create, construct_params({ :type => "itil_problems", :problem_id => create_problem.display_id }, {}))
      assert_response(400)
    end
    it("update deleted") do
      params = update_problem_task_params
      n = create_problem_task(:owner_id => @agent.id, :problem_id => create_problem.id)
      n.update_column(:deleted, true)
      put(:update, construct_params({ :id => n.display_id, :type => "itil_problems", :problem_id => problem_display_id(n) }, params))
      assert_response(404)
    end
    it("destroy deleted") do
      n = create_problem_task(:owner_id => @agent.id, :problem_id => create_problem.id)
      n.update_column(:deleted, true)
      delete(:destroy, construct_params(:id => n.display_id, :type => "itil_problems", :problem_id => problem_display_id(n)))
      assert_response(404)
    end

    it 'should render stack_rank key in task response when task sequencing is enabled' do
      task_obj = task
      get :show, controller_params(id: task_obj.display_id, problem_id: problem_display_id(task_obj), type: 'itil_problems')
      assert_response(200)
      task_response = JSON.parse(response.body)['task']
      expect(task_response.key?('stack_rank')).to eq(true)
    end

    context 'partner_migration' do
      before do
        Account.current.partner_migrations.create({
          domain: 'abishek.freshservice.com',
          partner_name: 'Abishek',
          migration_user_id: Agent.first.user_id,
          token: 'dummy',
          planned_start_date: Time.now.utc.to_datetime,
          planned_end_date: 2.days.from_now.utc.to_datetime
        })
      end

      after { Account.current.partner_migrations.destroy_all }

      it 'should create task with created date if partner migration' do
        params = create_task_params
        request.headers[::ApplicationConcern::MIGRATION_HEADER] = Account.current.partner_migrations.first.token
        params[:created_at] = 1.month.ago.utc
        problem = create_problem
        post(:create, construct_params({ type: 'itil_problems', problem_id: problem.display_id }, params))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(problem.itil_tasks.last.created_at.to_i).to be_eql params[:created_at].to_i
      end

      it 'should not create task with created date unless partner migration' do
        params = create_task_params
        params[:created_at] = 1.month.ago.utc
        post(:create, construct_params({ type: 'itil_problems', problem_id: create_problem.display_id }, params))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.load(response.body)
        expect(body.dig('errors', 0, 'message')).to be_eql(ErrorConstants::ERROR_MESSAGES[:invalid_field])
        expect(body.dig('errors', 0, 'field')).to be_eql('created_at')
      end
    end

    it_should_behave_like :itil_module_feature_pcr_task do
      let(:obj) { task.taskable }
      let(:module_name) { 'problem' }
    end

    describe 'Task Field-Level Business Rules' do
      before_all do
        create_custom_fields
        clear_task_custom_field_caches(:problem)
      end

      context 'when itsm_task_business_rule flag is enabled' do
        before do
          Account.current.enable_itsm_task_business_rule!
          @problem_obj = create_problem
          @workspace = @problem_obj.workspace || Workspace.find_by(display_id: Workspace.primary_workspace_display_id)
          stub_public_api
          @agent.make_current
          allow_any_instance_of(Account).to receive(:itsm_task_business_rule?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
          cleanup_business_rules
        end

        let(:problem_obj) { @problem_obj }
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
          field = account.task_fields_from_cache(:problem).find { |f| f.name == field_name }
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

          context '#remove options' do
            let(:update_task_obj) do
              @update_task_obj ||= create_problem_task(owner_id: @agent.id, problem_id: problem_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], workspace_id: problem_obj.workspace_id,)
            end

            context '#custom fields' do
              it 'throws error when trying to update with removed dropdown option' do
                delete_custom_fields
                create_custom_field(:dropdown, {
                  column_name: 'gf_number01',
                  name: 'cf_custom_dropdown',
                  choices: [{ id: '1', position: 1, value: 'Option 1' }, { id: '2', position: 2, value: 'Option 2' }, { id: '3', position: 3, value: 'Option 3' }]
                })
                clear_task_custom_field_caches(:problem)
                custom_dropdown = custom_field_for(:custom_dropdown)
                create_business_rule_with_task_custom_field(
                  custom_dropdown,
                  parent_type: 'problem',
                  form_type: BusinessRules::Constants::FORM_TYPE[:edit_form],
                  condition_data: { all: [{ name: 'status', operator: 'is', value: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open].to_s, evaluate_on: 'problem_task' }] },
                  action_data: { action: [{ name: [custom_dropdown.name],  values: [1, 2], property: 'remove' }] }
                )
                update_params = { custom_dropdown: 1 }
                put :update, construct_params({ id: update_task_obj.display_id, type: 'itil_problems', problem_id: problem_obj.display_id }, update_params)
                assert_response(400)
                # response_body = JSON.parse(response.body)
                # error = response_body['errors'].first
                # expect(response_body['description']).to eq('Validation failed')
                # expect(error['code']).to eq('invalid_value')
                # expect(error['field']).to eq('business_rules')
                # expect(error['message']).to eq('Business Rules Violated - customdropdown is invalid')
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
            Account.current.enable_itsm_problem_business_rule! if Account.current.respond_to?(:enable_itsm_problem_business_rule!)
            @agent.make_current
            @problem_obj = create_problem
          end

          after do
            cleanup_business_rules
          end

          let(:problem_obj) { @problem_obj }
          let(:task_obj) { create_problem_task(owner_id: @agent.id, problem_id: problem_obj.id) }

          context 'when business rule allows task actions' do
            it 'should allow task creation via API' do
              params = { title: Faker::Lorem.name, description: Faker::Lorem.paragraph }
              post(:create, construct_params({ type: 'itil_problems', problem_id: problem_obj.display_id }, params))
              assert_response(201)
            end

            it 'should allow task update via API' do
              params = { description: Faker::Lorem.paragraph }
              put(:update, construct_params({ id: task_obj.display_id, type: 'itil_problems', problem_id: problem_display_id(task_obj) }, params))
              assert_response(200)
            end

            it 'should allow task deletion via API' do
              delete(:destroy, construct_params({ type: 'itil_problems', problem_id: problem_display_id(task_obj), id: task_obj.display_id }))
              assert_response(204)
            end
          end
        end
      end

      context 'when itsm_task_business_rule flag is disabled' do
        before do
          setup
          allow_any_instance_of(Account).to receive(:itsm_task_business_rule?).and_return(false)
          @agent.make_current
          @problem_obj = create_problem
        end

        let(:problem_obj) { @problem_obj }
        let(:task_obj) { create_problem_task(owner_id: @agent.id, problem_id: problem_obj.id) }

        it 'should allow task creation without BR validation' do
          params = { title: Faker::Lorem.name, description: Faker::Lorem.paragraph }
          post(:create, construct_params({ type: 'itil_problems', problem_id: problem_obj.display_id }, params))
          assert_response(201)
        end

        it 'should allow task update without BR validation' do
          params = { description: Faker::Lorem.paragraph }
          put(:update, construct_params({ id: task_obj.display_id, type: 'itil_problems', problem_id: problem_display_id(task_obj) }, params))
          assert_response(200)
        end

        it 'should allow task deletion without BR validation' do
          delete(:destroy, construct_params({ type: 'itil_problems', problem_id: problem_display_id(task_obj), id: task_obj.display_id }))
          assert_response(204)
        end
      end

    end
  end
end
