# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_task_test_helper.rb')
require Rails.root.join('spec/support/problem_task_test_helper.rb')
require Rails.root.join('components/release/spec/helpers/release/release_task_test_helper.rb')
require Rails.root.join('spec/support/ticket_task_test_helper.rb')
require Rails.root.join('components/task/spec/helpers/task/business_rule_test_helper.rb')

RSpec.describe Itil::TaskBusinessRulesConcern, type: :controller do
  controller(ApplicationController) do
    include Itil::TaskBusinessRulesConcern
  end

  routes { Task::Engine.routes }

  include TaskHelper
  include TicketHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Change::ChangeTaskTestHelper
  include ProblemTaskTestHelper
  include Release::ReleaseTaskTestHelper
  include Ticket::TicketTaskTestHelper
  include BusinessRuleHelper
  include Task::BusinessRuleTestHelper

  before do
    setup
    @agent.make_current
    User.current = @agent
    allow(controller).to receive(:current_user).and_return(@agent)
    allow(controller).to receive(:api_current_user).and_return(@agent)
    allow(controller).to receive(:current_account).and_return(Account.current)
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
    allow(controller).to receive(:cname).and_return(:task)
    allow(controller).to receive(:controller_name).and_return('tasks')
    allow(controller).to receive(:action_name).and_return(:update_multiple)
  end

  describe 'included modules' do
    it 'should include BusinessRules::ExecControllerMethods' do
      expect(controller.class.ancestors).to include(BusinessRules::ExecControllerMethods)
    end

    it 'should include BusinessRules::ModelHelper' do
      expect(controller.class.ancestors).to include(BusinessRules::ModelHelper)
    end

    it 'should include Itil::TaskParentBrConcern' do
      expect(controller.class.ancestors).to include(Itil::TaskParentBrConcern)
    end

    it 'should include Itil::TaskFormBrConcern' do
      expect(controller.class.ancestors).to include(Itil::TaskFormBrConcern)
    end
  end

  describe '#task_business_rules_enabled?' do
    context 'when feature flag is enabled' do
      before do
        Account.current.enable_itsm_task_business_rule!
      end

      it 'should return true' do
        expect(controller.send(:task_business_rules_enabled?)).to be true
      end
    end

    context 'when feature flag is disabled' do
      before do
        allow(Account.current).to receive(:itsm_task_business_rule?).and_return(false)
      end

      it 'should return false' do
        expect(controller.send(:task_business_rules_enabled?)).to be false
      end
    end
  end

  describe '#remove_br_failed_tasks' do
    let(:ticket) { create_ticket }
    let!(:task1) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }
    let!(:task2) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }
    let!(:task3) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }

    before do
      controller.instance_variable_set(:@items, [task1, task2, task3])
    end

    context 'when @br_failed_tasks is nil' do
      it 'should not modify @items' do
        controller.instance_variable_set(:@br_failed_tasks, nil)
        original_items = controller.instance_variable_get(:@items).dup

        controller.send(:remove_br_failed_tasks)

        expect(controller.instance_variable_get(:@items)).to eq(original_items)
      end
    end

    context 'when @br_failed_tasks is empty' do
      it 'should not modify @items' do
        controller.instance_variable_set(:@br_failed_tasks, {})
        original_items = controller.instance_variable_get(:@items).dup

        controller.send(:remove_br_failed_tasks)

        expect(controller.instance_variable_get(:@items)).to eq(original_items)
      end
    end

    context 'when @br_failed_tasks has failed tasks' do
      it 'should remove failed tasks from @items' do
        controller.instance_variable_set(:@br_failed_tasks, {
          task1.display_id => { error_type: 'violated_business_rules' },
          task3.display_id => { error_type: 'violated_business_rules' }
        })

        controller.send(:remove_br_failed_tasks)

        remaining_items = controller.instance_variable_get(:@items)
        expect(remaining_items).to contain_exactly(task2)
        expect(remaining_items).not_to include(task1, task3)
      end
    end
  end

  describe '#private_api_request?' do
    context 'when params[:version] is "private"' do
      before do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({ version: 'private' }))
      end

      it 'should return true' do
        expect(controller.send(:private_api_request?)).to be true
      end
    end

    context 'when params[:version] is not "private" but controller responds to private_api?' do
      before do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({ version: 'public' }))
        allow(controller).to receive(:respond_to?).with(:private_api?).and_return(true)
      end

      it 'should return true if private_api? returns true' do
        allow(controller).to receive(:private_api?).and_return(true)
        expect(controller.send(:private_api_request?)).to be true
      end

      it 'should return false if private_api? returns false' do
        allow(controller).to receive(:private_api?).and_return(false)
        expect(controller.send(:private_api_request?)).to be false
      end
    end

    context 'when params[:version] is not "private" and controller does not respond to private_api?' do
      before do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({ version: 'public' }))
        allow(controller).to receive(:respond_to?).with(:private_api?).and_return(false)
      end

      it 'should return false' do
        expect(controller.send(:private_api_request?)).to be false
      end
    end
  end

  describe '#task_br_supported?' do
    let(:ticket) { create_ticket }
    let(:change) { create_change }
    let(:problem) { create_problem }
    let(:release) { create_release }

    context 'when task is nil' do
      it 'should return false' do
        expect(controller.send(:task_br_supported?, nil)).to be false
      end
    end

    context 'when task.taskable is nil' do
      let(:task) { instance_double(Itil::ItTask, taskable: nil, taskable_type: 'Helpdesk::Ticket') }

      it 'should return false' do
        expect(controller.send(:task_br_supported?, task)).to be false
      end
    end

    context 'when task has Ticket as parent' do
      let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }

      it 'should return true' do
        # task.taskable_type returns the class name, need to check if it matches SUPPORTED_PARENT_CLASSES
        expect(task.taskable_type).to eq('Helpdesk::Ticket')
        expect(controller.send(:task_br_supported?, task)).to be true
      end
    end

    context 'when task has Change as parent' do
      let(:task) { create_change_task(change_id: change.id, owner_id: @agent.id) }

      it 'should return true' do
        expect(controller.send(:task_br_supported?, task)).to be true
      end
    end

    context 'when task has Problem as parent' do
      let(:task) { create_problem_task(problem_id: problem.id, owner_id: @agent.id) }

      it 'should return true' do
        expect(controller.send(:task_br_supported?, task)).to be true
      end
    end

    context 'when task has Release as parent' do
      let(:task) { create_release_task(release_id: release.id, owner_id: @agent.id) }

      it 'should return false' do
        expect(controller.send(:task_br_supported?, task)).to be false
      end
    end
  end

  describe '#bulk_task_params' do
    context 'when controller has cname method' do
      before do
        allow(controller).to receive(:cname).and_return(:task_bulk_action)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new({
            task_bulk_action: {
              ids: [1, 2, 3],
              status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed],
              owner_id: @agent.id
            }
          })
        )
      end

      it 'should extract params excluding ids' do
        result = controller.send(:bulk_task_params)

        expect(result).to be_a(Hash)
        expect(result[:status]).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
        expect(result[:owner_id]).to eq(@agent.id)
        expect(result).not_to have_key(:ids)
        expect(result).not_to have_key('ids')
      end
    end

    context 'when controller does not have cname method' do
      before do
        allow(controller).to receive(:cname).and_return(nil)
        allow(controller).to receive(:controller_name).and_return('tasks')
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new({
            task: {
              ids: [1, 2, 3],
              status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
            }
          })
        )
      end

      it 'should use controller_name.singularize' do
        result = controller.send(:bulk_task_params)

        expect(result).to be_a(Hash)
        expect(result[:status]).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
        expect(result).not_to have_key(:ids)
      end
    end

    context 'when params for controller name are not present' do
      before do
        allow(controller).to receive(:cname).and_return(:task_bulk_action)
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
      end

      it 'should return empty hash' do
        result = controller.send(:bulk_task_params)

        expect(result).to eq({})
      end
    end

    context 'when params are ActionController::Parameters' do
      before do
        allow(controller).to receive(:cname).and_return(:task_bulk_action)
        params_hash = ActionController::Parameters.new({
          task_bulk_action: {
            ids: [1, 2],
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
          }
        })
        allow(controller).to receive(:params).and_return(params_hash)
      end

      it 'should convert to unsafe hash and exclude ids' do
        result = controller.send(:bulk_task_params)

        expect(result).to be_a(Hash)
        expect(result[:status]).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
        expect(result).not_to have_key(:ids)
      end
    end
  end

  describe 'integration with included concerns' do
    it 'should have access to TaskParentBRConcern methods' do
      expect(controller).to respond_to(:validate_task_action_business_rules)
      expect(controller).to respond_to(:validate_bulk_tasks_parent_br_rules)
    end

    it 'should have access to TaskFormBRConcern methods' do
      expect(controller).to respond_to(:validate_bulk_tasks_form_br_rules)
    end

    it 'should have access to BusinessRules::ExecControllerMethods' do
      expect(controller).to respond_to(:br_action_configured?)
    end

    it 'should have access to BusinessRules::ModelHelper' do
      expect(controller).to respond_to(:br_action_resticted?)
    end
  end
end
