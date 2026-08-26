# frozen_string_literal: true

require "#{ROOT}/components/task/lib/task/services/privilege_validator"

RSpec.describe Task::Services::PrivilegeValidator, type: :unit do
  before(:all) do
    String.class_eval do
      def demodulize
        split('::').last
      end
    end
  end
  let(:user) { instance_double('User', id: 1) }
  let(:task) { instance_double('Itil::ItTask', owner_id: 1, group_id: 10, taskable_type: 'Helpdesk::Ticket', taskable: taskable_entity) }
  let(:taskable_entity) { instance_double('Helpdesk::Ticket', id: 100) }
  let(:acl_interface) { class_double('Users::Acl::PublicInterface') }
  let(:agent_groups_relation) { instance_double('ActiveRecord::Relation') }

  before do
    stub_const('User', Class.new) unless defined?(User)
    stub_const('Users::Acl::PublicInterface', acl_interface)
    allow(User).to receive(:current).and_return(user)
    allow(user).to receive(:agent_groups).and_return(agent_groups_relation)
    allow(agent_groups_relation).to receive(:pluck).with(:group_id).and_return([10, 20, 30])
  end

  describe 'constants' do
    describe 'PRIVILEGE_MAP' do
      it 'maps problem_task to manage_problem_tasks' do
        expect(described_class::PRIVILEGE_MAP[:problem_task]).to eq(:manage_problem_tasks)
      end

      it 'maps change_task to manage_change_tasks' do
        expect(described_class::PRIVILEGE_MAP[:change_task]).to eq(:manage_change_tasks)
      end

      it 'maps ticket_task to manage_ticket_tasks' do
        expect(described_class::PRIVILEGE_MAP[:ticket_task]).to eq(:manage_ticket_tasks)
      end

      it 'is frozen' do
        expect(described_class::PRIVILEGE_MAP).to be_frozen
      end
    end

    describe 'TASKABLE_PRIVILEGES' do
      it 'maps ticket to manage_tickets' do
        expect(described_class::TASKABLE_PRIVILEGES[:ticket]).to eq(:manage_tickets)
      end

      it 'maps change to view_changes' do
        expect(described_class::TASKABLE_PRIVILEGES[:change]).to eq(:view_changes)
      end

      it 'maps problem to view_problems' do
        expect(described_class::TASKABLE_PRIVILEGES[:problem]).to eq(:view_problems)
      end

      it 'is frozen' do
        expect(described_class::TASKABLE_PRIVILEGES).to be_frozen
      end
    end
  end

  describe '.view_privilege?' do
    context 'when taskable_privilege? returns true' do
      before do
        allow(acl_interface).to receive(:privilege?).and_return(true)
      end

      it 'returns true' do
        result = described_class.view_privilege?(module_type: :ticket_task, entity: task)

        expect(result).to be true
        expect(acl_interface).to have_received(:privilege?).once
        expect(task).not_to have_received(:owner_id)
      end
    end

    context 'when taskable_privilege? returns false' do
      before do
        allow(acl_interface).to receive(:privilege?).and_return(false)
      end

      it 'returns true when task is owned by user' do
        result = described_class.view_privilege?(module_type: :ticket_task, entity: task)

        expect(result).to be true
      end

      it 'returns true when task belongs to user group' do
        task = instance_double('Itil::ItTask', owner_id: 999, group_id: 10, taskable_type: 'Helpdesk::Ticket', taskable: taskable_entity)
        result = described_class.view_privilege?(module_type: :ticket_task, entity: task)

        expect(result).to be true
      end

      it 'returns false when task is not owned and not in user group' do
        task = instance_double('Itil::ItTask', owner_id: 999, group_id: 999, taskable_type: 'Helpdesk::Ticket', taskable: taskable_entity)
        result = described_class.view_privilege?(module_type: :ticket_task, entity: task)

        expect(result).to be false
      end
    end

    context 'with custom user parameter' do
      let(:custom_user) { instance_double('User', id: 2) }
      let(:custom_agent_groups) { instance_double('ActiveRecord::Relation') }

      before do
        allow(custom_user).to receive(:agent_groups).and_return(custom_agent_groups)
        allow(custom_agent_groups).to receive(:pluck).with(:group_id).and_return([40, 50])
        allow(acl_interface).to receive(:privilege?).and_return(false)
      end

      it 'uses the provided user instead of User.current' do
        task_with_custom_owner = instance_double('Itil::ItTask', owner_id: 2, group_id: 40, taskable_type: 'Helpdesk::Ticket', taskable: taskable_entity)

        result = described_class.view_privilege?(module_type: :ticket_task, entity: task_with_custom_owner, user: custom_user)

        expect(result).to be true
        expect(User).not_to have_received(:current)
      end
    end

    context 'with different taskable types' do
      before do
        allow(acl_interface).to receive(:privilege?).and_return(true)
      end

      it 'handles Helpdesk::Ticket taskable type' do
        ticket_task = instance_double('Itil::ItTask', taskable_type: 'Helpdesk::Ticket', taskable: taskable_entity)

        described_class.view_privilege?(module_type: :ticket_task, entity: ticket_task)

        expect(acl_interface).to have_received(:privilege?).with(
          privilege: :manage_tickets,
          entity: taskable_entity
        )
      end

      it 'handles Itil::Change taskable type' do
        change_entity = instance_double('Itil::Change', id: 200)
        change_task = instance_double('Itil::ItTask', taskable_type: 'Itil::Change', taskable: change_entity)

        described_class.view_privilege?(module_type: :change_task, entity: change_task)

        expect(acl_interface).to have_received(:privilege?).with(
          privilege: :view_changes,
          entity: change_entity
        )
      end

      it 'handles Itil::Problem taskable type' do
        problem_entity = instance_double('Itil::Problem', id: 300)
        problem_task = instance_double('Itil::ItTask', taskable_type: 'Itil::Problem', taskable: problem_entity)

        described_class.view_privilege?(module_type: :problem_task, entity: problem_task)

        expect(acl_interface).to have_received(:privilege?).with(
          privilege: :view_problems,
          entity: problem_entity
        )
      end
    end
  end

  describe '.edit_privilege?' do
    context 'when manage_task_privilege? returns true' do
      before do
        allow(acl_interface).to receive(:privilege?).and_return(true)
      end

      it 'returns true without checking assignment' do
        result = described_class.edit_privilege?(module_type: :ticket_task, entity: task)

        expect(result).to be true
        expect(acl_interface).to have_received(:privilege?).once
        expect(task).not_to have_received(:owner_id)
      end
    end

    context 'when manage_task_privilege? returns false' do
      before do
        allow(acl_interface).to receive(:privilege?).and_return(false)
      end

      it 'returns true when task is owned by user' do
        result = described_class.edit_privilege?(module_type: :ticket_task, entity: task)

        expect(result).to be true
      end

      it 'returns true when task belongs to user group' do
        task = instance_double('Itil::ItTask', owner_id: 999, group_id: 10, taskable_type: 'Helpdesk::Ticket', taskable: taskable_entity)
        result = described_class.edit_privilege?(module_type: :ticket_task, entity: task)

        expect(result).to be true
      end

      it 'returns false when task is not owned and not in user group' do
        task = instance_double('Itil::ItTask', owner_id: 999, group_id: 999, taskable_type: 'Helpdesk::Ticket', taskable: taskable_entity)
        result = described_class.edit_privilege?(module_type: :ticket_task, entity: task)

        expect(result).to be false
      end
    end

    context 'with different module types' do
      before do
        allow(acl_interface).to receive(:privilege?).and_return(true)
      end

      it 'uses correct privilege for problem_task' do
        problem_task = instance_double('Itil::ItTask', owner_id: 1, group_id: 10, taskable_type: 'Itil::Problem', taskable: taskable_entity)
        described_class.edit_privilege?(module_type: :problem_task, entity: problem_task)

        expect(acl_interface).to have_received(:privilege?).with(
          privilege: :manage_problem_tasks,
          entity: taskable_entity
        )
      end

      it 'uses correct privilege for change_task' do
        change_task = instance_double('Itil::ItTask', owner_id: 1, group_id: 10, taskable_type: 'Itil::Change', taskable: taskable_entity)
        described_class.edit_privilege?(module_type: :change_task, entity: change_task)

        expect(acl_interface).to have_received(:privilege?).with(
          privilege: :manage_change_tasks,
          entity: taskable_entity
        )
      end

      it 'uses correct privilege for ticket_task' do
        described_class.edit_privilege?(module_type: :ticket_task, entity: task)

        expect(acl_interface).to have_received(:privilege?).with(
          privilege: :manage_ticket_tasks,
          entity: taskable_entity
        )
      end

      it 'converts string module_type to symbol' do
        described_class.edit_privilege?(module_type: 'ticket_task', entity: task)

        expect(acl_interface).to have_received(:privilege?).with(
          privilege: :manage_ticket_tasks,
          entity: taskable_entity
        )
      end
    end

    context 'with custom user parameter' do
      let(:custom_user) { instance_double('User', id: 2) }
      let(:custom_agent_groups) { instance_double('ActiveRecord::Relation') }

      before do
        allow(custom_user).to receive(:agent_groups).and_return(custom_agent_groups)
        allow(custom_agent_groups).to receive(:pluck).with(:group_id).and_return([40, 50])
        allow(acl_interface).to receive(:privilege?).and_return(false)
      end

      it 'uses the provided user instead of User.current' do
        task_with_custom_owner = instance_double('Itil::ItTask', owner_id: 2, group_id: 40, taskable_type: 'Helpdesk::Ticket', taskable: taskable_entity)

        result = described_class.edit_privilege?(module_type: :ticket_task, entity: task_with_custom_owner, user: custom_user)

        expect(result).to be true
        expect(User).not_to have_received(:current)
      end
    end
  end

  context 'when user has no agent groups' do
    before do
      allow(agent_groups_relation).to receive(:pluck).with(:group_id).and_return([])
      allow(acl_interface).to receive(:privilege?).and_return(false)
    end

    it 'returns false when task is not owned' do
      task_not_owned = instance_double('Itil::ItTask', owner_id: 999, group_id: 10, taskable_type: 'Helpdesk::Ticket', taskable: taskable_entity)

      result = described_class.view_privilege?(module_type: :ticket_task, entity: task_not_owned)

      expect(result).to be false
    end
  end

  context 'when task has nil group_id' do
    let(:task) { instance_double('Itil::ItTask', owner_id: 999, group_id: nil, taskable_type: 'Helpdesk::Ticket', taskable: taskable_entity) }

    before do
      allow(acl_interface).to receive(:privilege?).and_return(false)
    end

    it 'returns false when task is not owned' do
      result = described_class.view_privilege?(module_type: :ticket_task, entity: task)

      expect(result).to be false
    end
  end

  context 'when ACL raises an error' do
    before do
      allow(acl_interface).to receive(:privilege?).and_raise(StandardError, 'ACL error')
    end

    it 'propagates the error' do
      expect do
        described_class.view_privilege?(module_type: :ticket_task, entity: task)
      end.to raise_error(StandardError, 'ACL error')
    end
  end
end
