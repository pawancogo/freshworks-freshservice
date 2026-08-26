# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/release/spec/helpers/release/release_task_test_helper.rb')
module Release
  RSpec.describe ReleaseTasksController, type: :controller, v2_controller: true do
    include(Release::ReleaseTaskTestHelper)
    include Itil::ItilModuleHelper
    include Itil::ReleaseHelper
    include TaskHelper
    routes { Task::Engine.routes }

    before { setup }

    def wrap_cname(params)
      { release_task: params }
    end

    def release
      @account.releases.last or create_release(release_params)
    end

    def task
      first_task = Itil::ItTask.where(taskable_type: 'Itil::Release', deleted: false).first
      first_task or create_release_task(owner_id: @agent.id, release_id: release.id)
    end

    def update_release_task_params
      { description: Faker::Lorem.paragraph }
    end

    def create_task_params
      { title: Faker::Lorem.name, description: Faker::Lorem.paragraph }
    end

    let(:user) { add_test_agent(@account) }

    it 'show' do
      task_obj = task
      get(:show, controller_params(id: task_obj.display_id, release_id: release_display_id(task_obj), type: 'itil_releases'))
      assert_response(200)
    end

    it 'show object not present'  do
      get(:show, controller_params(id: 999, type: 'itil_releases', release_id: release.display_id))
      assert_response(404)
    end

    context '#create' do
      it 'with valid params and permissions' do
        params = create_task_params
        post :create, construct_params({ type: 'itil_releases', release_id: release.display_id }, params)
        result = parse_response(@response.body)
        assert_response(201)
        expect(result['task']['title']).to eq(params[:title])
        expect(result['task']['description']).to eq(params[:description])
      end

      it 'with invalid field' do
        params = { test123: 'test' }
        post :create, construct_params({ release_id: release.display_id, type: 'itil_releases' }, params)
        assert_response(400)
      end

      it 'with missing params' do
        post :create, construct_params({ type: 'itil_releases', release_id: release.display_id }, {})
        assert_response(400)
      end

      it 'without sufficient permissions' do
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_release_tasks, nil, {options: {workspace_id: @account.releases.find_by(id: task.taskable_id)&.workspace_id, account_level_access: false}}).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_releases, nil, {options: {workspace_id: @account.releases.find_by(id: task.taskable_id)&.workspace_id, account_level_access: false}}).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_releases, nil, {options: {workspace_id: @account.releases.find_by(id: task.taskable_id)&.workspace_id, account_level_access: false}}).and_return(false)

        params = create_task_params
        post :create, construct_params({ type: 'itil_releases', release_id: release.display_id }, params)
        assert_response(403)
      end
    end

    context '#destroy' do
      it 'task with invalid id' do
        delete :destroy, construct_params(type: 'itil_releases', id: '78798', release_id: release.display_id)
        assert_response(:missing)
      end

      it 'task with valid id' do
        task_obj = create_release_task(owner_id: @agent.id, release_id: release.id)
        task_obj.update(deleted: false)
        params = construct_params(type: 'itil_releases', release_id: release_display_id(task_obj), id: task_obj.display_id)
        delete :destroy, params
        assert_response(204)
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
        post(:create, construct_params({ type: 'itil_releases', release_id: release.display_id }, params))
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expect(release.itil_tasks.last.created_at.to_i).to be_eql params[:created_at].to_i
      end

      it 'should not create task with created date unless partner migration' do
        params = create_task_params
        params[:created_at] = 1.month.ago.utc
        post(:create, construct_params({ type: 'itil_releases', release_id: release.display_id }, params))
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        body = JSON.load(response.body)
        expect(body.dig('errors', 0, 'message')).to be_eql(ErrorConstants::ERROR_MESSAGES[:invalid_field])
        expect(body.dig('errors', 0, 'field')).to be_eql('created_at')
      end
    end

    context '#update' do
      it 'with empty params' do
        task_obj = task
        params = construct_params({ id: task_obj.display_id, type: 'itil_releases', release_id: release_display_id(task_obj) })
        put :update, params
        assert_response(400)
      end

      it 'with extra invalid params' do
        payload = update_release_task_params.merge(junk: 'test')
        params = construct_params({ id: task.display_id, type: 'itil_releases', release_id: release_display_id(task) }, payload)
        put :update, params
        assert_response(400)
        match_json([bad_request_error_pattern('junk', :invalid_field)])
      end

      it 'with invalid field' do
        params = { test123: 'test' }
        task_obj = task
        put :update, construct_params({ id: task_obj.display_id, type: 'itil_releases', release_id: release_display_id(task_obj) }, params)
        assert_response(400)
      end

      it 'without sufficient permissions' do
        allow_any_instance_of(ReleaseTasksController).to receive(:valid_assignee?).and_return(false)

        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_release_tasks, nil, {options: {workspace_id: @account.releases.find_by(id: task.taskable_id)&.workspace_id, account_level_access: false}}).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_releases, nil, {options: {workspace_id: @account.releases.find_by(id: task.taskable_id)&.workspace_id, account_level_access: false}}).and_return(false)
        allow_any_instance_of(User).to receive(:privilege?).with(:edit_releases, nil, {options: {workspace_id: @account.releases.find_by(id: task.taskable_id)&.workspace_id, account_level_access: false}}).and_return(false)

        payload = update_release_task_params
        params = construct_params({ id: task.display_id, type: 'itil_releases', release_id: release_display_id(task) }, payload)
        put :update, params
        assert_response(403)
      end
    end

    it 'should render stack_rank key in task response when release ember is enabled' do
      allow_any_instance_of(Account).to receive(:release_task_sequencing?).and_return(true)
      task_obj = task
      get :show, controller_params(id: task_obj.display_id, release_id: release_display_id(task_obj), type: 'itil_releases')
      assert_response(200)
      task_response = JSON.parse(response.body)['task']
      expect(task_response.key?('stack_rank')).to eq(true)
    end

    it 'update tasks API without stack rank' do
      task
      create_task_dependency(release, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
      allow_any_instance_of(Release::ReleaseTasksController).to receive(:privilege?).with(:manage_release_tasks, release, {options: {workspace_id: release.workspace_id}}).and_return(true)
      task2 = create_release_task(owner_id: user.id, release_id: release.id)
      params_hash = { id: task2.display_id, action: 'update', type: 'itil_releases', release_id: release.display_id}
      put :update_tasks, construct_params(params_hash)
      assert_response(200)
      tasks = JSON.parse(response.body)['tasks']
      task_2_response = tasks.find { |task| task['id'] == task2.display_id }
      expect(task_2_response['stack_rank']).to be_nil
    end

    it 'update tasks API with stack rank' do
      task.update(stack_rank: 1)
      create_task_dependency(release, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
      allow_any_instance_of(Release::ReleaseTasksController).to receive(:privilege?).with(:manage_release_tasks, release, {options: {workspace_id: release.workspace_id}}).and_return(true)
      allow_any_instance_of(Release::ReleaseTasksController).to receive(:privilege?).with(:reorder_release_tasks, release, {options: {workspace_id: release.workspace_id}}).and_return(true)

      task2 = create_release_task(owner_id: user.id, release_id: release.id)
      task2.update(stack_rank: 2)
      params_hash = { id: task2.display_id, action: 'update', stack_rank: 1, type: 'itil_releases', release_id: release.display_id}
      put :update_tasks, construct_params(params_hash)
      assert_response(200)
      tasks = JSON.parse(response.body)['tasks']
      task_2_response = tasks.find { |task| task['id'] == task2.display_id }
      expect(task_2_response['stack_rank']).to be(1)
    end

    it 'update tasks API with stack rank without sufficient permissions' do
      task.update(stack_rank: 1)
      create_task_dependency(release, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
      allow_any_instance_of(Release::ReleaseTasksController).to receive(:privilege?).with(:manage_release_tasks, release, {options: {workspace_id: release.workspace_id}}).and_return(true)
      allow_any_instance_of(Release::ReleaseTasksController).to receive(:privilege?).with(:reorder_release_tasks, release, {options: {workspace_id: release.workspace_id}}).and_return(false)

      task2 = create_release_task(owner_id: user.id, release_id: release.id)
      task2.update(stack_rank: 2)
      params_hash = { id: task2.display_id, action: 'update', stack_rank: 1, type: 'itil_releases', release_id: release.display_id}
      put :update_tasks, construct_params(params_hash)
      assert_response(403)
    end

    it 'toggle dependency' do
      allow_any_instance_of(Release::ReleaseTasksController).to receive(:privilege?).with(:edit_release_tasks_dependency, release, {options: {workspace_id: release.workspace_id}}).and_return(true)
      task
      task.update(stack_rank: 1)
      task2 = create_release_task(owner_id: user.id, release_id: release.id)
      task2.update(stack_rank: 2)
      put :update_dependency, construct_params(release_id: release.display_id, type: 'itil_releases', dependency_type: Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start], retain_completed_tasks: true)
      assert_response(200)
      tasks = JSON.parse(response.body)['tasks']
      task_2_response = tasks.find { |task| task['id'] == task2.display_id }

      # second task should be blocked by the first one because of their ordering
      expect(task_2_response['status']).to eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked])
    end

    it 'toggle dependency without required privilege' do
      allow_any_instance_of(Release::ReleaseTasksController).to receive(:privilege?).with(:edit_release_tasks_dependency, release, {options: {workspace_id: release.workspace_id}}).and_return(false)
      task
      task.update(stack_rank: 1)
      task2 = create_release_task(owner_id: user.id, release_id: release.id)
      task2.update(stack_rank: 2)
      put :update_dependency, construct_params(release_id: release.display_id, type: 'itil_releases', dependency_type: Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start], retain_completed_tasks: true)
      assert_response(403)
    end

    it_should_behave_like :itil_module_feature_pcr_task do
      let(:obj) { task.taskable }
      let(:module_name) { 'release' }
    end

    private

    def release_display_id(task_obj)
      @account.releases.find_by(id: task_obj.taskable_id)&.display_id
    end
  end
end
