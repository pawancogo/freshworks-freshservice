# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_task_test_helper.rb')
require Rails.root.join('spec/support/problem_task_test_helper.rb')
require Rails.root.join('spec/support/ticket_task_test_helper.rb')
require Rails.root.join('components/task/spec/helpers/task/business_rule_test_helper.rb')
require Rails.root.join('components/release/spec/helpers/release/release_task_test_helper.rb')

RSpec.describe Itil::TaskParentBrConcern, type: :controller do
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
  include Ticket::TicketTaskTestHelper
  include Release::ReleaseTaskTestHelper
  include BusinessRuleHelper
  include Task::BusinessRuleTestHelper

  before do
    setup
    @agent.make_current
    User.current = @agent
    allow(controller).to receive(:current_user).and_return(@agent)
    allow(controller).to receive(:api_current_user).and_return(@agent)
    allow(controller).to receive(:current_account).and_return(Account.current)
    allow(controller).to receive(:private_api?).and_return(true)
    allow(controller).to receive(:ember_source?).and_return(false)
    allow(controller).to receive(:is_native_mobile?).and_return(false)
    allow(controller).to receive(:mobile_br_request?).and_return(false)
    allow(controller).to receive(:cname).and_return(:task)
    allow(controller).to receive(:action_name).and_return(:create)
    allow(controller).to receive(:action).and_return(:create)
    allow(controller).to receive(:render_errors)
    ensure_business_rules_enabled
    Account.current.enable_itsm_task_business_rule!
  end

  after do
    Account.current.business_rules.destroy_all
  end

  describe '#validate_task_action_business_rules' do
    context 'when task_business_rules_enabled? returns false' do
      before do
        allow(controller).to receive(:task_business_rules_enabled?).and_return(false)
        controller.instance_variable_set(:@parent, create_ticket)
      end

      it 'should return true without validation' do
        result = controller.send(:validate_task_action_business_rules)
        expect(result).to be true
        expect(Task::ParentBusinessRules::ValidatorFactory).not_to receive(:build)
      end
    end

    context 'when parent is not present' do
      before do
        controller.instance_variable_set(:@parent, nil)
      end

      it 'should return true without validation' do
        result = controller.send(:validate_task_action_business_rules)
        expect(result).to be true
      end
    end

    context 'when parent is present' do
      let(:ticket) { create_ticket }

      before do
        controller.instance_variable_set(:@parent, ticket)
      end

      it 'should call ValidatorFactory.build' do
        expect(Task::ParentBusinessRules::ValidatorFactory).to receive(:build).with(
          parent: ticket,
          action_name: :create,
          params: anything,
          controller: controller
        ).and_call_original

        controller.send(:validate_task_action_business_rules)
      end

      it 'should call validate on the returned validator' do
        validator = instance_double(Task::ParentBusinessRules::ItilBusinessRulesV1Validator)
        allow(Task::ParentBusinessRules::ValidatorFactory).to receive(:build).and_return(validator)
        expect(validator).to receive(:validate)

        controller.send(:validate_task_action_business_rules)
      end
    end
  end

  describe 'Task Action Business Rules Validation' do
    context 'for Ticket parent entity' do
      let(:ticket) { create_ticket }
      let(:task) { create_task(owner_id: @agent.id, taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket') }

      before do
        controller.instance_variable_set(:@parent, ticket)
        allow(controller).to receive(:action_name).and_return(action)
      end

      context 'when creating a task (add_task action)' do
        let(:action) { :create }

        before do
          ensure_business_rules_enabled
          Account.current.enable_itsm_task_business_rule!
        end

        it 'should use ItilBusinessRulesV1Validator for ticket' do
          expect(Task::ParentBusinessRules::ValidatorFactory.build(
            parent: ticket,
            action_name: action,
            params: {},
            controller: controller
          )).to be_a(Task::ParentBusinessRules::ItilBusinessRulesV1Validator)
        end

        it 'should validate parent ticket business rules for add_task action when no BR restricts it' do
          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be true
        end

        it 'should return false if add_task action is restricted by BR' do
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
            workspace_id: ticket.workspace_id,
            state: BusinessRules::Constants::STATE[:active]
          )

          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be false
        end
      end

      context 'when updating a task (edit_task action)' do
        let(:action) { :update }

        before do
          controller.instance_variable_set(:@item, task)
          allow(controller).to receive(:task_business_rules_enabled?).and_return(true)
        end

        it 'should validate parent ticket business rules for edit_task action when no BR restricts it' do
          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be true
        end

        it 'should return false if edit_task action is restricted by BR' do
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
            workspace_id: ticket.workspace_id,
            state: BusinessRules::Constants::STATE[:active]
          )

          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be false
        end
      end

      context 'when deleting a task (delete_task action)' do
        let(:action) { :destroy }

        before do
          controller.instance_variable_set(:@item, task)
          allow(controller).to receive(:task_business_rules_enabled?).and_return(true)
        end

        it 'should validate parent ticket business rules for delete_task action when no BR restricts it' do
          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be true
        end

        it 'should return false if delete_task action is restricted by BR' do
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
            workspace_id: ticket.workspace_id,
            state: BusinessRules::Constants::STATE[:active]
          )

          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be false
        end
      end
    end

    context 'for Change parent entity' do
      let(:change) { create_change }
      let(:task) { create_change_task(owner_id: @agent.id, change_id: change.id) }

      before do
        controller.instance_variable_set(:@parent, change)
        allow(controller).to receive(:action_name).and_return(action)
      end

      context 'when creating a task (add_task action)' do
        let(:action) { :create }

        before do
          ensure_business_rules_enabled
          Account.current.enable_itsm_task_business_rule!
        end

        it 'should use ItilBusinessRulesV1Validator for change' do
          expect(Task::ParentBusinessRules::ValidatorFactory.build(
            parent: change,
            action_name: action,
            params: {},
            controller: controller
          )).to be_a(Task::ParentBusinessRules::ItilBusinessRulesV1Validator)
        end

        it 'should validate parent change business rules for add_task action when no BR restricts it' do
          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be true
        end

        it 'should return false if add_task action is restricted by BR' do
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
            workspace_id: change.workspace_id,
            state: BusinessRules::Constants::STATE[:active]
          )

          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be false
        end
      end

      context 'when updating a task (edit_task action)' do
        let(:action) { :update }

        before do
          controller.instance_variable_set(:@item, task)
          allow(controller).to receive(:task_business_rules_enabled?).and_return(true)
        end

        it 'should validate parent change business rules for edit_task action when no BR restricts it' do
          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be true
        end

        it 'should return false if edit_task action is restricted by BR' do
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
            workspace_id: change.workspace_id,
            state: BusinessRules::Constants::STATE[:active]
          )

          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be false
        end
      end

      context 'when deleting a task (delete_task action)' do
        let(:action) { :destroy }

        before do
          controller.instance_variable_set(:@item, task)
          allow(controller).to receive(:task_business_rules_enabled?).and_return(true)
        end

        it 'should validate parent change business rules for delete_task action when no BR restricts it' do
          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be true
        end

        it 'should return false if delete_task action is restricted by BR' do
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
            workspace_id: change.workspace_id,
            state: BusinessRules::Constants::STATE[:active]
          )

          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be false
        end
      end
    end

    context 'for Problem parent entity' do
      let(:problem) { create_problem }
      let(:task) { create_problem_task(owner_id: @agent.id, problem_id: problem.id) }

      before do
        controller.instance_variable_set(:@parent, problem)
        allow(controller).to receive(:action_name).and_return(action)
        allow(controller).to receive(:params).and_return({ task: { id: task&.display_id } })
      end

      context 'when creating a task (add_task action)' do
        let(:action) { :create }

        before do
          ensure_business_rules_enabled
          Account.current.enable_itsm_task_business_rule!
        end

        it 'should use ItilBusinessRulesV2Validator for problem' do
          expect(Task::ParentBusinessRules::ValidatorFactory.build(
            parent: problem,
            action_name: action,
            params: {},
            controller: controller
          )).to be_a(Task::ParentBusinessRules::ItilBusinessRulesV2Validator)
        end

        it 'should validate parent problem business rules for add_task action when no BR restricts it' do
          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be true
        end

      end

      context 'when updating a task (edit_task action)' do
        let(:action) { :update }

        before do
          controller.instance_variable_set(:@item, task)
          allow(controller).to receive(:task_business_rules_enabled?).and_return(true)
        end

        it 'should validate parent problem business rules for edit_task action when no BR restricts it' do
          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be true
        end

      end

      context 'when deleting a task (delete_task action)' do
        let(:action) { :destroy }

        before do
          controller.instance_variable_set(:@item, task)
          allow(controller).to receive(:task_business_rules_enabled?).and_return(true)
        end

        it 'should validate parent problem business rules for delete_task action when no BR restricts it' do
          result = controller.send(:validate_task_action_business_rules)
          expect(result).to be true
        end

      end
    end
  end

  describe '#validate_bulk_tasks_parent_br_rules' do
    let(:ticket) { create_ticket }
    let!(:task1) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }
    let!(:task2) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }

    before do
      controller.instance_variable_set(:@items, [task1, task2])
      allow(controller).to receive(:action_name).and_return(:update_multiple)
      allow(controller).to receive(:task_business_rules_enabled?).and_return(true)
    end

    context 'when task_business_rules_enabled? returns false' do
      before do
        allow(controller).to receive(:task_business_rules_enabled?).and_return(false)
      end

      it 'should return early without validation' do
        expect(Task::ParentBusinessRules::ValidatorFactory).not_to receive(:build)
        controller.send(:validate_bulk_tasks_parent_br_rules)
      end
    end

    context 'when items are blank' do
      before do
        controller.instance_variable_set(:@items, [])
      end

      it 'should return early without validation' do
        expect(Task::ParentBusinessRules::ValidatorFactory).not_to receive(:build)
        controller.send(:validate_bulk_tasks_parent_br_rules)
      end
    end

    context 'when items are present and BR validation fails' do
      before do
        # Re-set @items to ensure we have the actual task objects (not nil)
        controller.instance_variable_set(:@items, [task1, task2])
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
          workspace_id: ticket.workspace_id,
          state: BusinessRules::Constants::STATE[:active]
        )
      end

      it 'should record failures in @br_failed_tasks' do
        controller.send(:validate_bulk_tasks_parent_br_rules)

        br_failed_tasks = controller.instance_variable_get(:@br_failed_tasks)
        expect(br_failed_tasks).to be_present
        expect(br_failed_tasks.keys).to include(task1.display_id, task2.display_id)
      end

      it 'should remove failed tasks from @items' do
        # Store task IDs before validation
        task1_id = task1.display_id
        task2_id = task2.display_id

        controller.send(:validate_bulk_tasks_parent_br_rules)

        items = controller.instance_variable_get(:@items)
        # Verify tasks are removed by checking display_ids (similar to task_form_br_concern_spec)
        item_ids = items.compact.map(&:display_id)
        expect(item_ids).not_to include(task1_id, task2_id)
      end
    end

    context 'when items are present and BR validation passes' do
      it 'should not record any failures' do
        controller.send(:validate_bulk_tasks_parent_br_rules)

        br_failed_tasks = controller.instance_variable_get(:@br_failed_tasks)
        expect(br_failed_tasks).not_to be_nil
        expect(br_failed_tasks).to be_empty
      end
    end

    context 'when items are present but none are BR supported' do
      let(:release) { create_release }
      let!(:release_task1) { create_release_task(release_id: release.id, owner_id: @agent.id) }
      let!(:release_task2) { create_release_task(release_id: release.id, owner_id: @agent.id) }

      before do
        controller.instance_variable_set(:@items, [release_task1, release_task2])
        allow(controller).to receive(:action_name).and_return(:update_multiple)
        allow(controller).to receive(:task_business_rules_enabled?).and_return(true)
      end

      it 'should return early when supported_items is blank' do
        expect(Task::ParentBusinessRules::ValidatorFactory).not_to receive(:build)
        controller.send(:validate_bulk_tasks_parent_br_rules)

        br_failed_tasks = controller.instance_variable_get(:@br_failed_tasks)
        expect(br_failed_tasks).to eq({})
      end
    end
  end

  describe 'Business Rules Integration' do
    context 'when business rule restricts add_task for ticket' do
      let(:ticket) { create_ticket }

      before do
        controller.instance_variable_set(:@parent, ticket)
        allow(controller).to receive(:action_name).and_return(:create)
        ensure_business_rules_enabled
        Account.current.enable_itsm_task_business_rule!
      end

      it 'should prevent task creation when BR restricts add_task' do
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
          workspace_id: ticket.workspace_id,
          state: BusinessRules::Constants::STATE[:active]
        )

        result = controller.send(:validate_task_action_business_rules)
        expect(result).to be false
      end

      it 'should allow task creation when BR does not restrict add_task' do
        result = controller.send(:validate_task_action_business_rules)
        expect(result).to be true
      end
    end
  end

  describe '#build_parent_validator' do
    it 'returns nil when validator factory returns nil' do
      allow(Task::ParentBusinessRules::ValidatorFactory).to receive(:build).and_return(nil)
      controller.instance_variable_set(:@parent, create_ticket)

      result = controller.send(:build_parent_validator, create_ticket, :create)

      expect(result).to be_nil
    end

    it 'returns validator when factory returns validator' do
      validator = double('validator')
      allow(Task::ParentBusinessRules::ValidatorFactory).to receive(:build).and_return(validator)

      result = controller.send(:build_parent_validator, create_ticket, :create)

      expect(result).to eq(validator)
    end
  end

  describe '#resolved_bulk_action_name' do
    it 'returns :update for :update_multiple action' do
      allow(controller).to receive(:action_name).and_return(:update_multiple)

      result = controller.send(:resolved_bulk_action_name)

      expect(result).to eq(:update)
    end

    it 'returns :destroy for :delete_multiple action' do
      allow(controller).to receive(:action_name).and_return(:delete_multiple)

      result = controller.send(:resolved_bulk_action_name)

      expect(result).to eq(:destroy)
    end

    it 'returns action_name for other actions' do
      allow(controller).to receive(:action_name).and_return(:create)

      result = controller.send(:resolved_bulk_action_name)

      expect(result).to eq(:create)
    end
  end

  describe '#validate_parent_tasks' do
    let(:ticket) { create_ticket }
    let!(:task1) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }
    let!(:task2) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }

    before do
      ensure_business_rules_enabled
      Account.current.enable_itsm_task_business_rule!
      controller.instance_variable_set(:@items, [task1, task2])
      controller.instance_variable_set(:@br_failed_tasks, {})
      allow(controller).to receive(:action_name).and_return(:update_multiple)
      allow(controller).to receive(:task_business_rules_enabled?).and_return(true)
    end

    it 'returns early when validator is nil' do
      allow(controller).to receive(:build_parent_validator).and_return(nil)

      controller.send(:validate_parent_tasks, ticket, [task1, task2])

      br_failed_tasks = controller.instance_variable_get(:@br_failed_tasks)
      expect(br_failed_tasks).to be_empty
    end

    it 'records failures when validation fails' do
      validator = double('validator')
      allow(validator).to receive(:validate_and_collect_errors).and_return({ valid: false })
      allow(controller).to receive(:build_parent_validator).and_return(validator)

      controller.send(:validate_parent_tasks, ticket, [task1, task2])

      br_failed_tasks = controller.instance_variable_get(:@br_failed_tasks)
      expect(br_failed_tasks).to have_key(task1.display_id)
      expect(br_failed_tasks).to have_key(task2.display_id)
    end
  end

  describe '#validate_task_action_business_rules' do
    it 'returns true when validator is nil' do
      controller.instance_variable_set(:@parent, create_ticket)
      allow(controller).to receive(:task_business_rules_enabled?).and_return(true)
      allow(controller).to receive(:action_name).and_return(:create)
      allow(controller).to receive(:build_parent_validator).and_return(nil)

      result = controller.send(:validate_task_action_business_rules)

      expect(result).to be true
    end
  end
end
