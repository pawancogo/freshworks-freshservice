# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Problem::ProblemTasksController, type: :controller, v2_controller: true do
  routes { Task::Engine.routes }

  include ProblemTaskTestHelper
  include Itil::ProblemHelper
  include TaskHelper

  let(:problem) { create_problem }

  let(:user) { add_test_agent(@account) }

  def wrap_cname(params)
    { problem_note: params }
  end

  before(:each) do
    setup
  end

  def note
    @note ||= create_problem_note(user_id: @agent.id, problem_id: create_problem.id)
  end

  describe '#index' do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      after(:each) do
        stub_public_api
      end

      it 'should list tasks' do
        create_problem_task(owner_id: @agent.id, problem_id: problem.id)
        create_problem_task(owner_id: @agent.id, problem_id: problem.id)
        get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['meta']['has_next']).to be_eql(false)
      end

      it 'should list tasks data with meta' do
        35.times do
          create_problem_task(owner_id: @agent.id, problem_id: problem.id)
        end
        get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['meta']['has_next']).to be_eql(true)
      end
    end

    it 'check update_tasks API without stank rank param flow' do
      prob_obj = problem
      create_task_dependency(prob_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
      allow_any_instance_of(Problem::ProblemTasksController).to receive(:privilege?).with(:manage_problem_tasks, prob_obj, {options: {workspace_id: prob_obj.workspace_id}}).and_return(true)
      task2 = create_problem_task(owner_id: user.id, problem_id: problem.id)
      params_hash = { id: task2.display_id, action: 'update', type: 'itil_problems', problem_id: prob_obj.display_id}
      put :update_tasks, construct_params(params_hash)
      assert_response(200)
    end

    it 'check update_tasks API with stank rank param flow' do
      prob_obj = problem
      create_task_dependency(prob_obj, Itil::ItTaskDependency::DEPENDENCY_TYPES[:finish_to_start])
      allow_any_instance_of(Problem::ProblemTasksController).to receive(:privilege?).with(:reorder_problem_tasks, prob_obj, {options: {workspace_id: prob_obj.workspace_id}}).and_return(true)
      task2 = create_problem_task(owner_id: user.id, problem_id: problem.id)
      params_hash = { id: task2.display_id, action: 'update', stack_rank: 1, type: 'itil_problems', problem_id: prob_obj.display_id}
      put :update_tasks, construct_params(params_hash)
      assert_response(200)
    end

    it 'update_dependency api without stank rank' do
      prob_obj = problem
      open_tasks, completed_tasks, expected_pattern = [], [], []
      3.times do
        open_tasks << create_problem_task(owner_id: user.id, problem_id: problem.id)
      end
      3.times do
        completed_tasks << create_problem_task(owner_id: user.id, problem_id: problem.id)
      end
      completed_tasks.each_with_index do |task, _idx|
        expected_pattern << { id: task.display_id, status: task.status }
      end
      expected_pattern << { id: open_tasks[0].display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open] }
      (1..2).each do |idx|
        expected_pattern << { id: open_tasks[idx].display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:blocked] }
      end
      put :update_dependency, construct_params(problem_id: prob_obj.display_id, type: 'itil_problems', dependency_type: 1, retain_completed_tasks: true)
      assert_response(200)
    end

    context 'public' do
      before(:each) do
        stub_public_api
      end

      it 'should list tasks without meta' do
        create_problem_task(owner_id: @agent.id, problem_id: problem.id)
        create_problem_task(owner_id: @agent.id, problem_id: problem.id)
        get :index, controller_params({ problem_id: problem.display_id, type: 'itil_problems' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['meta']).to be_eql(nil)
      end
    end
  end
end
