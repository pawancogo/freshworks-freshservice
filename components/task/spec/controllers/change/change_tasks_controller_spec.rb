require_relative '../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_task_test_helper.rb')
require Rails.root.join('components/task/spec/helpers/task/business_rule_test_helper.rb')
module Change
  RSpec.describe ChangeTasksController, type: :controller, v2_controller: true do
    include(Change::ChangeTaskTestHelper)
    include Itil::ChangeHelper
    include TaskHelper
    include BusinessRuleHelper
    include Task::BusinessRuleTestHelper
    routes { Task::Engine.routes }

    before { setup }
    def wrap_cname(params)
      { :change_task => params }
    end
    def change
      change = (@account.itil_changes.last or create_change(change_params))
      change
    end
    def task
      (Itil::ItTask.where(:taskable_type => "Itil::Change", :deleted => false).first or create_change_task(:owner_id => @agent.id, :change_id => change.id))
    end
    def update_change_task_params
      description = Faker::Lorem.paragraph
      params_hash = { :description => description }
      params_hash
    end
    def create_task_params
      params_hash = { :title => Faker::Lorem.name, :description => Faker::Lorem.paragraph }
      params_hash
    end
    it("show") do
      task_obj = task
      get(:show, controller_params(:id => task_obj.display_id, :change_id => change_display_id(task_obj), :type => "itil_changes"))
      assert_response(200)
    end
    it("show object not present") do
      get(:show, controller_params(:id => 999, :type => "itil_changes", :change_id => change.display_id))
      assert_response(404)
    end
    it("create") do
      params = create_task_params
      post(:create, construct_params({ :type => "itil_changes", :change_id => change.display_id }, params))
      result = parse_response(@response.body)
      assert_response(201)
    end
    it("destroy invalid id") do
      delete(:destroy, construct_params(:type => "itil_changes", :id => "78798", :change_id => change.display_id))
      assert_response(:missing)
    end
    it("destroy change task") do
      params = create_task_params
      post(:create, construct_params({ type: 'itil_changes', change_id: change.display_id }, params))
      task_obj = Itil::ItTask.where(:taskable_type => "Itil::Change").first
      task_obj.update_column(:deleted, false)
      delete(:destroy, construct_params(:type => "itil_changes", :change_id => change_display_id(task_obj), :id => task_obj.display_id))
      assert_response(204)
    end
    it("update empty params") do
      params_hash = {}
      task_obj = task
      put(:update, construct_params({ :id => task_obj.display_id, :type => "itil_changes", :change_id => change_display_id(task_obj) }, params_hash))
      assert_response(400)
    end
    it("update extra params invalid") do
      params_hash = update_change_task_params.merge(:junk => "test")
      put(:update, construct_params({ :id => task.display_id, :type => "itil_changes", :change_id => change_display_id(task) }, params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("junk", :invalid_field)])
    end
    it("update with invalid field") do
      params = { :test123 => "test" }
      post(:create, construct_params({ :change_id => change.display_id, :type => "itil_changes" }, params))
      assert_response(400)
    end
    it("update with invalid field") do
      params = { :test123 => "test" }
      task_obj = task
      put(:update, construct_params({ :id => task_obj.display_id, :type => "itil_changes", :change_id => change_display_id(task_obj) }, params))
      assert_response(400)
    end
    it("create missing params") do
      post(:create, construct_params({ :type => "itil_changes", :change_id => change.display_id }, {}))
      assert_response(400)
    end
    it("update deleted") do
      params = update_change_task_params
      n = task
      n.update_column(:deleted, true)
      put(:update, construct_params({ :id => n.display_id, :type => "itil_changes", :change_id => change_display_id(n) }, params))
      assert_response(404)
      n.update_column(:deleted, false)
    end
    it("destroy deleted") do
      n = task
      n.update_column(:deleted, true)
      delete(:destroy, construct_params(:id => n.display_id, :type => "itil_changes", :change_id => change_display_id(n)))
      assert_response(404)
      n.update_column(:deleted, false)
    end

    it 'should render stack_rank key in task response' do
      task_obj = task
      get :show, controller_params(id: task_obj.display_id, change_id: change_display_id(task_obj), type: 'itil_changes')
      assert_response(200)
      task_response = JSON.parse(response.body)['task']
      expect(task_response.key?('stack_rank')).to eq(true)
    end

    context 'Task Sequencing Cases' do

      before(:each) do
        stub_private_api
      end

      before_all do
        form.destroy if form
        task_fields = FormService::ItTaskFields.get_default_fields
        task_fields.detect { |field|  field[:name] == 'status' }[:choices] = change_task_statuses
        task_form = @account.safe_send('build_change_task_form', name: 'Change Task Form', fields: task_fields)
        task_form.save!
        @account.clear_task_fields_from_cache(:change)
      end

      it 'Tasks should not get reordered based on dependency if the user does not have the necessary privilege' do
        change_obj = change
        allow_any_instance_of(Change::ChangeTasksController).to receive(:privilege?).with(:edit_change_tasks_dependency, change_obj, {options: {workspace_id: change_obj.workspace_id}}).and_return(false)
        open_tasks, completed_tasks, expected_pattern = [], [], []
        3.times do
          open_tasks << create_change_task(owner_id: @agent.id, change_id: change_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
        end
        3.times do
          completed_tasks << create_change_task(owner_id: @agent.id, change_id: change_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
        end
        stack_rank = 0
        completed_tasks.each_with_index do |task, _idx|
          expected_pattern << {id: task.display_id, status: task.status, stack_rank: stack_rank += 1}
        end
        expected_pattern << {id: open_tasks[0].display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: stack_rank += 1}
        (1..2).each do |idx|
          expected_pattern << {id: open_tasks[idx].display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: stack_rank += 1}
        end
        put :update_dependency, construct_params(change_id: change_obj.display_id, type: 'itil_changes', dependency_type: 1, retain_completed_tasks: true)
        assert_response(403)
      end

      it 'completed tasks should get stacked at the top when dependency is enabled and YES option is chosen' do
        change_obj = change
        open_tasks, completed_tasks, expected_pattern = [], [], []
        3.times do
          open_tasks << create_change_task(owner_id: @agent.id, change_id: change_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], skip_validation: true)
        end
        3.times do
          completed_tasks << create_change_task(owner_id: @agent.id, change_id: change_obj.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
        end
        stack_rank = 0
        completed_tasks.each_with_index do |task, _idx|
          expected_pattern << {id: task.display_id, status: task.status, stack_rank: stack_rank += 1}
        end
        expected_pattern << {id: open_tasks[0].display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: stack_rank += 1}
        (1..2).each do |idx|
          expected_pattern << {id: open_tasks[idx].display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: stack_rank += 1}
        end
        put :update_dependency, construct_params(change_id: change_obj.display_id, type: 'itil_changes', dependency_type: 1, retain_completed_tasks: true)
        assert_response(200)
        expect(change_obj.task_dependency).to be_present
        expect(change_obj.task_dependency.finish_to_start_dependency?).to eq(true)
        resultant_tasks = JSON.parse(response.body)['tasks']
        expect(resultant_tasks).not_to be_empty
        resultant_tasks.each_with_index do |task, idx|
          expect(task['id']).to eq(expected_pattern[idx][:id])
          expect(task['status']).to eq(expected_pattern[idx][:status])
          expect(task['stack_rank']).to eq(expected_pattern[idx][:stack_rank])
        end
      end

      it 'check update_tasks API without stank rank param flow' do
        change_obj = change
        create_task_dependency(change_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
        allow_any_instance_of(Change::ChangeTasksController).to receive(:privilege?).with(:manage_change_tasks, change_obj, {options: {workspace_id: change_obj.workspace_id}}).and_return(true)
        task2 = create_change_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        params_hash = {id: task2.display_id, action: 'update', type: 'itil_changes', change_id: change_obj.display_id}
        put :update_tasks, construct_params(params_hash)
        assert_response(200)
      end

      it 'input stackrank scenario - with/without privileges' do
        change_obj = change
        create_task_dependency(change_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
        allow_any_instance_of(Change::ChangeTasksController).to receive(:privilege?).with(:reorder_change_tasks, change_obj, {options: {workspace_id: change_obj.workspace_id}}).and_return(true)

        # merging task2 and task1(completed and non blocked)
        task1 = create_change_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        task2 = create_change_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        task3 = create_change_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        task4 = create_change_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)

        params_hash = {id: task2.display_id, stack_rank: 1, action: 'update', type: 'itil_changes', change_id: change_obj.display_id}
        put :update_tasks, construct_params(params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
        ]
        validate_task_response(response, expected_pattern)
        change_obj.reload.itil_tasks.destroy_all

        # merging task4 and task3 (blocked and blocked)
        task1 = create_change_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        task2 = create_change_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        task3 = create_change_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        task4 = create_change_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)

        params_hash = {id: task4.display_id, stack_rank: 3, action: 'update', type: 'itil_changes', change_id: change_obj.display_id}
        put :update_tasks, construct_params(params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
        ]
        validate_task_response(response, expected_pattern)
        change_obj.reload.itil_tasks.destroy_all

        # merging task2 and task3 (non blocked and blocked)
        task1 = create_change_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        task2 = create_change_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        task3 = create_change_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        task4 = create_change_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 4, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)

        params_hash = {id: task3.display_id, stack_rank: 2, action: 'update', type: 'itil_changes', change_id: change_obj.display_id}
        put :update_tasks, construct_params(params_hash)
        assert_response(200)

        expected_pattern = [
          {id: task1.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1},
          {id: task2.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2},
          {id: task3.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2},
          {id: task4.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3}
        ]
        validate_task_response(response, expected_pattern)
        change_obj.reload.itil_tasks.destroy_all

        # merging to duplicate stack ranks
        create_change_task( title: 'completed', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], stack_rank: 1, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        create_change_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 2, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        Task::TaskCreateService.call(task_params: { title: 'open', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], stack_rank: 2, user_id: @agent.id }, skip_validation: true, parent_obj: change_obj, options: { total_tasks: change_obj.itil_tasks.count }).item
        task4 = create_change_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 3, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)

        params_hash = {id: task4.display_id, stack_rank: 2, action: 'update', type: 'itil_changes', change_id: change_obj.display_id}
        allow_any_instance_of(Change::ChangeTasksController).to receive(:privilege?).with(:reorder_change_tasks, change_obj, {options: {workspace_id: change_obj.workspace_id}}).and_return(false)
        put :update_tasks, construct_params(params_hash)
        assert_response(403)
        change_obj.reload.itil_tasks.destroy_all
      end

      it 'should update dependent tasks status during status update when user has required privilege' do
        change_obj = change
        create_task_dependency(change_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
        allow_any_instance_of(Change::ChangeTasksController).to receive(:privilege?).with(:manage_change_tasks, change_obj, {options: {workspace_id: change_obj.workspace_id}}).and_return(true)
        task1 = create_change_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        task2 = create_change_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        params_hash = update_change_task_params.merge(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
        put :update, construct_params({ id: task1.display_id, type: 'itil_changes', change_id: change_obj.display_id }, params_hash)
        assert_response(200)
        expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
        expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
      end

      it 'should not update dependent tasks status during status update when user does not have required privilege' do
        change_obj = change
        create_task_dependency(change_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
        allow_any_instance_of(Change::ChangeTasksController).to receive(:privilege?).with(:manage_change_tasks, change_obj, {options: {workspace_id: change_obj.workspace_id}}).and_return(false)
        task1 = create_change_task( title: 'inprogress', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], stack_rank: 1, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        create_change_task( title: 'blocked', status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked], stack_rank: 2, user_id: @agent.id, taskable_type: 'Itil::Change', change_id: change_obj.id, skip_validation: true)
        params_hash = update_change_task_params.merge(status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
        put :update, construct_params({ id: task1.display_id, type: 'itil_changes', change_id: change_obj.display_id }, params_hash)
        assert_response(403)
      end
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
        post(:create, construct_params({ type: 'itil_changes', change_id: change.display_id }, params))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(change.itil_tasks.last.created_at.to_i).to be_eql params[:created_at].to_i
      end

      it 'should not create task with created date unless partner migration' do
        params = create_task_params
        params[:created_at] = 1.month.ago.utc
        post(:create, construct_params({ type: 'itil_changes', change_id: change.display_id }, params))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.load(response.body)
        expect(body.dig('errors', 0, 'message')).to be_eql(ErrorConstants::ERROR_MESSAGES[:invalid_field])
        expect(body.dig('errors', 0, 'field')).to be_eql('created_at')
      end
    end

    it_should_behave_like :itil_module_feature_pcr_task do
      let(:obj) { task.taskable }
      let(:module_name) { 'change' }
    end

    context 'Task Business Rules' do
      describe 'Parent Business Rules Validation' do
        context 'when itsm_task_business_rule flag is enabled' do
          before do
            setup
            ensure_business_rules_enabled
            Account.current.enable_itsm_task_business_rule!
            @agent.make_current
            @change_obj = create_change
          end

          after do
            Account.current.business_rules.destroy_all
          end

          context 'when business rule restricts add_task' do
            let(:change_obj) { @change_obj }

            before do
              create_business_rule(
                module_type: BusinessRules::Constants::MODULE_TYPE[:change],
                form_type: BusinessRules::Constants::FORM_TYPE[:both],
                user_type: BusinessRules::Constants::USER_TYPE[:agent],
                rule_type: BusinessRules::Constants::RULE_TYPE[:both],
                rule_data: {
                  action_data: {
                    action: [{ name: [BusinessRules::Constants::ADD_TASK], property: 'disable' }]
                  },
                  condition_data: { all: nil }
                },
                workspace_id: change_obj.workspace_id,
                state: BusinessRules::Constants::STATE[:active]
              )
            end

            it 'should prevent task creation via API' do
              params = { title: Faker::Lorem.name, description: Faker::Lorem.paragraph }
              post(:create, construct_params({ type: 'itil_changes', change_id: change_obj.display_id }, params))
              assert_response(400)
              response_body = parse_response(@response.body)
              expect(response_body['errors']).to be_present
              error = response_body['errors'].first
              expect(error['field']).to eq('business_rules')
              expect(error['message']).to eq("Business Rules Violated - task can't be added")
            end
          end

          context 'when business rule restricts edit_task' do
            let(:change_obj) { @change_obj }
            let(:task_obj) { create_change_task(owner_id: @agent.id, change_id: change_obj.id) }

            before do
              create_business_rule(
                module_type: BusinessRules::Constants::MODULE_TYPE[:change],
                form_type: BusinessRules::Constants::FORM_TYPE[:both],
                user_type: BusinessRules::Constants::USER_TYPE[:agent],
                rule_type: BusinessRules::Constants::RULE_TYPE[:both],
                rule_data: {
                  action_data: {
                    action: [{ name: [BusinessRules::Constants::EDIT_TASK], property: 'disable' }]
                  },
                  condition_data: { all: nil }
                },
                workspace_id: change_obj.workspace_id,
                state: BusinessRules::Constants::STATE[:active]
              )
            end

            it 'should prevent task update via API' do
              params = { description: Faker::Lorem.paragraph }
              put(:update, construct_params({ id: task_obj.display_id, type: 'itil_changes', change_id: change_display_id(task_obj) }, params))
              assert_response(400)
              response_body = parse_response(@response.body)
              expect(response_body['errors']).to be_present
              error = response_body['errors'].first
              expect(error['field']).to eq('business_rules')
              expect(error['message']).to eq("Business Rules Violated - task can't be updated")
            end

            it 'should prevent task reorder via update_tasks API' do
              params = { id: task_obj.display_id, action: 'update', stack_rank: 1 }
              put(:update_tasks, construct_params({ type: 'itil_changes', change_id: change_display_id(task_obj) }, params))
              assert_response(400)
              response_body = parse_response(@response.body)
              expect(response_body['errors']).to be_present
              error = response_body['errors'].first
              expect(error['field']).to eq('business_rules')
              expect(error['message']).to eq("Business Rules Violated - task can't be updated")
            end
          end

          context 'when business rule restricts delete_task' do
            let(:change_obj) { @change_obj }
            let(:task_obj) { create_change_task(owner_id: @agent.id, change_id: change_obj.id) }

            before do
              task_obj.update!(deleted: false)
              create_business_rule(
                module_type: BusinessRules::Constants::MODULE_TYPE[:change],
                form_type: BusinessRules::Constants::FORM_TYPE[:both],
                user_type: BusinessRules::Constants::USER_TYPE[:agent],
                rule_type: BusinessRules::Constants::RULE_TYPE[:both],
                rule_data: {
                  action_data: {
                    action: [{ name: [BusinessRules::Constants::DELETE_TASK], property: 'disable' }]
                  },
                  condition_data: { all: nil }
                },
                workspace_id: change_obj.workspace_id,
                state: BusinessRules::Constants::STATE[:active]
              )
            end

            it 'should prevent task deletion via API' do
              delete(:destroy, construct_params({ type: 'itil_changes', change_id: change_display_id(task_obj), id: task_obj.display_id }))
              assert_response(400)
              response_body = parse_response(@response.body)
              expect(response_body['errors']).to be_present
              error = response_body['errors'].first
              expect(error['field']).to eq('business_rules')
              expect(error['message']).to eq("Business Rules Violated - task can't be deleted")
            end
          end

          context 'when business rule allows task actions' do
            let(:change_obj) { @change_obj }
            let(:task_obj) { create_change_task(owner_id: @agent.id, change_id: change_obj.id) }

            before do
              create_business_rule(
                module_type: BusinessRules::Constants::MODULE_TYPE[:change],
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
                workspace_id: change_obj.workspace_id,
                state: BusinessRules::Constants::STATE[:active]
              )
            end

            it 'should allow task creation via API' do
              params = { title: Faker::Lorem.name, description: Faker::Lorem.paragraph }
              post(:create, construct_params({ type: 'itil_changes', change_id: change_obj.display_id }, params))
              assert_response(201)
            end

            it 'should allow task update via API' do
              params = { description: Faker::Lorem.paragraph }
              put(:update, construct_params({ id: task_obj.display_id, type: 'itil_changes', change_id: change_display_id(task_obj) }, params))
              assert_response(200)
            end

            it 'should allow task deletion via API' do
              task_obj.update!(deleted: false)
              delete(:destroy, construct_params({ type: 'itil_changes', change_id: change_display_id(task_obj), id: task_obj.display_id }))
              assert_response(204)
            end
          end
        end

        context 'when itsm_task_business_rule flag is disabled' do
          before do
            setup
            allow(Account.current).to receive(:itsm_task_business_rule?).and_return(false)
            @agent.make_current
            @change_obj = create_change
          end

          let(:change_obj) { @change_obj }
          let(:task_obj) { create_change_task(owner_id: @agent.id, change_id: change_obj.id) }

          it 'should allow task creation without BR validation' do
            params = { title: Faker::Lorem.name, description: Faker::Lorem.paragraph }
            post(:create, construct_params({ type: 'itil_changes', change_id: change_obj.display_id }, params))
            assert_response(201)
          end

          it 'should allow task update without BR validation' do
            params = { description: Faker::Lorem.paragraph }
            put(:update, construct_params({ id: task_obj.display_id, type: 'itil_changes', change_id: change_display_id(task_obj) }, params))
            assert_response(200)
          end

          it 'should allow task deletion without BR validation' do
            task_obj.update!(deleted: false)
            delete(:destroy, construct_params({ type: 'itil_changes', change_id: change_display_id(task_obj), id: task_obj.display_id }))
            assert_response(204)
          end
        end
      end

    end

    private

    def change_display_id(task_obj)
      change_obj = @account.itil_changes.find_by(id: task_obj.taskable_id)
      change_obj.display_id
    end

    def validate_task_response(response, expected_pattern)
      resultant_tasks = JSON.parse(response.body)['tasks']
      expect(resultant_tasks).not_to be_empty
      resultant_tasks_validation(resultant_tasks, expected_pattern)
    end

    def resultant_tasks_validation(resultant_tasks, expected_pattern)
      idx = 0
      while idx < resultant_tasks.length
        task = resultant_tasks[idx]
        expect(task['id']).to eq(expected_pattern[idx][:id])
        expect(task['status']).to eq(expected_pattern[idx][:status])
        expect(task['stack_rank']).to eq(expected_pattern[idx][:stack_rank])
        idx += 1
      end
    end

    def form
      @account.change_task_form
    end

    def change_task_statuses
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
          allow_any_instance_of(Account).to receive(:itsm_task_business_rule?).and_return(true)
          allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:br_system_action_enabled?).and_return(true)
          @agent.make_current
          @change_obj = create_change
        end

        after do
          Account.current.business_rules.destroy_all
        end

        context 'when business rule restricts add_task' do
          let(:change_obj) { @change_obj }

          before do
            create_business_rule(
              module_type: BusinessRules::Constants::MODULE_TYPE[:change],
              form_type: BusinessRules::Constants::FORM_TYPE[:both],
              user_type: BusinessRules::Constants::USER_TYPE[:agent],
              rule_type: BusinessRules::Constants::RULE_TYPE[:both],
              rule_data: {
                action_data: {
                  action: [{ name: [BusinessRules::Constants::ADD_TASK], property: 'disable' }]
                },
                condition_data: { all: nil }
              },
              workspace_id: change_obj.workspace_id,
              state: BusinessRules::Constants::STATE[:active]
            )
          end

          it 'should prevent task creation via API' do
            params = { title: Faker::Lorem.name, description: Faker::Lorem.paragraph }
            post(:create, construct_params({ type: 'itil_changes', change_id: change_obj.display_id }, params))
            assert_response(400)
            response_body = parse_response(@response.body)
            expect(response_body['errors']).to be_present
            error = response_body['errors'].first
            expect(error['field']).to eq('business_rules')
            expect(error['message']).to eq("Business Rules Violated - task can't be added")
          end
        end

        context 'when business rule restricts edit_task' do
          let(:change_obj) { @change_obj }
          let(:task_obj) { create_change_task(owner_id: @agent.id, change_id: change_obj.id) }

          before do
            create_business_rule(
              module_type: BusinessRules::Constants::MODULE_TYPE[:change],
              form_type: BusinessRules::Constants::FORM_TYPE[:both],
              user_type: BusinessRules::Constants::USER_TYPE[:agent],
              rule_type: BusinessRules::Constants::RULE_TYPE[:both],
              rule_data: {
                action_data: {
                  action: [{ name: [BusinessRules::Constants::EDIT_TASK], property: 'disable' }]
                },
                condition_data: { all: nil }
              },
              workspace_id: change_obj.workspace_id,
              state: BusinessRules::Constants::STATE[:active]
            )
          end

          it 'should prevent task update via API' do
            params = { description: Faker::Lorem.paragraph }
            put(:update, construct_params({ id: task_obj.display_id, type: 'itil_changes', change_id: change_display_id(task_obj) }, params))
            assert_response(400)
            response_body = parse_response(@response.body)
            expect(response_body['errors']).to be_present
            error = response_body['errors'].first
            expect(error['field']).to eq('business_rules')
            expect(error['message']).to eq("Business Rules Violated - task can't be updated")
          end

          it 'should prevent task reorder via update_tasks API' do
            params = { id: task_obj.display_id, action: 'update', stack_rank: 1 }
            put(:update_tasks, construct_params({ type: 'itil_changes', change_id: change_display_id(task_obj) }, params))
            assert_response(400)
            response_body = parse_response(@response.body)
            expect(response_body['errors']).to be_present
            error = response_body['errors'].first
            expect(error['field']).to eq('business_rules')
            expect(error['message']).to eq("Business Rules Violated - task can't be updated")
          end
        end

        context 'when business rule restricts delete_task' do
          let(:change_obj) { @change_obj }
          let(:task_obj) { create_change_task(owner_id: @agent.id, change_id: change_obj.id) }

          before do
            task_obj.update!(deleted: false)
            create_business_rule(
              module_type: BusinessRules::Constants::MODULE_TYPE[:change],
              form_type: BusinessRules::Constants::FORM_TYPE[:both],
              user_type: BusinessRules::Constants::USER_TYPE[:agent],
              rule_type: BusinessRules::Constants::RULE_TYPE[:both],
              rule_data: {
                action_data: {
                  action: [{ name: [BusinessRules::Constants::DELETE_TASK], property: 'disable' }]
                },
                condition_data: { all: nil }
              },
              workspace_id: change_obj.workspace_id,
              state: BusinessRules::Constants::STATE[:active]
            )
          end

          it 'should prevent task deletion via API' do
            delete(:destroy, construct_params({ type: 'itil_changes', change_id: change_display_id(task_obj), id: task_obj.display_id }))
            assert_response(400)
            response_body = parse_response(@response.body)
            expect(response_body['errors']).to be_present
            error = response_body['errors'].first
            expect(error['field']).to eq('business_rules')
            expect(error['message']).to eq("Business Rules Violated - task can't be deleted")
          end
        end

        context 'when business rule allows task actions' do
          let(:change_obj) { @change_obj }
          let(:task_obj) { create_change_task(owner_id: @agent.id, change_id: change_obj.id) }

          before do
            create_business_rule(
              module_type: BusinessRules::Constants::MODULE_TYPE[:change],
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
              workspace_id: change_obj.workspace_id,
              state: BusinessRules::Constants::STATE[:active]
            )
          end

          it 'should allow task creation via API' do
            params = { title: Faker::Lorem.name, description: Faker::Lorem.paragraph }
            post(:create, construct_params({ type: 'itil_changes', change_id: change_obj.display_id }, params))
            assert_response(201)
          end

          it 'should allow task update via API' do
            params = { description: Faker::Lorem.paragraph }
            put(:update, construct_params({ id: task_obj.display_id, type: 'itil_changes', change_id: change_display_id(task_obj) }, params))
            assert_response(200)
          end

          it 'should allow task deletion via API' do
            task_obj.update!(deleted: false)
            delete(:destroy, construct_params({ type: 'itil_changes', change_id: change_display_id(task_obj), id: task_obj.display_id }))
            assert_response(204)
          end
        end
      end

      context 'when itsm_task_business_rule flag is disabled' do
        before do
          setup
          allow(Account.current).to receive(:itsm_task_business_rule?).and_return(false)
          @agent.make_current
          @change_obj = create_change
        end

        let(:change_obj) { @change_obj }
        let(:task_obj) { create_change_task(owner_id: @agent.id, change_id: change_obj.id) }

        it 'should allow task creation without BR validation' do
          params = { title: Faker::Lorem.name, description: Faker::Lorem.paragraph }
          post(:create, construct_params({ type: 'itil_changes', change_id: change_obj.display_id }, params))
          assert_response(201)
        end

        it 'should allow task update without BR validation' do
          params = { description: Faker::Lorem.paragraph }
          put(:update, construct_params({ id: task_obj.display_id, type: 'itil_changes', change_id: change_display_id(task_obj) }, params))
          assert_response(200)
        end

        it 'should allow task deletion without BR validation' do
          task_obj.update!(deleted: false)
          delete(:destroy, construct_params({ type: 'itil_changes', change_id: change_display_id(task_obj), id: task_obj.display_id }))
          assert_response(204)
        end
      end
    end
  end
end
