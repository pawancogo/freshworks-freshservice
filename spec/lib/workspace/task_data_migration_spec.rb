# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workspace::TaskDataMigration do
  include GroupHelper
  include Ticket::TicketFieldsTestHelper
  include Ticket::TicketsTestHelper
  include WorkspaceHelper
  include DataMigrationHelper
  include Itil::ItilModuleHelper
  include Workspace::Migration::TaskDataMigrationService

  before_all do
    @account.reload
    setup_source_ws
    setup_target_ws
    setup_groups
    @user = @agent.reload
  end

  before(:each) do
    @user.make_current
    allow_any_instance_of(Account).to(receive(:global_workspace_from_cache).and_return(@global_ws))
  end

  describe '#migrate' do
    context 'when task migration is triggered and group mapping is empty' do
      before_all do
        clean_group_mappings
      end

      it 'task should not move to target workspace' do
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        ticket = create_ticket({workspace_id: @source_workspace.display_id}, @s_group)
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        migration = described_class.new(migrate_params(migration_rec, task))
        migration.migrate
        task.reload
        expect(task.workspace_id).to eq(@source_workspace.display_id)
      end
    end

    context 'when task migration is triggered and group is present' do
      before_all do
        setup_group_mappings
      end

      it 'task should move successfully to target workspace with callbacks' do
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        attributes = {workspace_id: @target_workspace.display_id}
        task.migrate(attributes, true)
        task.reload
        expect(task.workspace_id).to eq(@target_workspace.display_id)
      end

      it 'task should move successfully and updated two task sequencing keys value to false' do
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        attributes = {workspace_id: @target_workspace.display_id}
        task.migrate(attributes, true)
        task.reload
        expect(task.is_dependent_task).to be_falsey
        expect(task.has_dependent_tasks).to be_falsey
      end

      it 'task should move successfully to target workspace run full pre and post migration callbacks when ola_enabled is true' do
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        attributes = {workspace_id: @target_workspace.display_id}
        allow(Account).to receive(:ola_enabled?).and_return(true)
        task.migrate(attributes, false)
        described_class.new.send(:transaction_callbacks, task)
        task.reload
        expect(task.workspace_id).to eq(@target_workspace.display_id)
      end

      it 'task should move successfully to target workspace run full pre and post migration callbacks when ola_enabled is false' do
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        attributes = {workspace_id: @target_workspace.display_id}
        allow_any_instance_of(Account).to(receive(:ola_policy_enabled?).and_return(false))
        task.migrate(attributes, false)
        described_class.new.send(:transaction_callbacks, task)
        task.reload
        expect(task.workspace_id).to eq(@target_workspace.display_id)
      end

      it 'task should move successfully to target workspace run full pre and post migration callbacks when task_state_changed is true' do
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        allow_any_instance_of(Itil::ItTask).to receive_message_chain(:task_state, :changed?).and_return(true)
        expect(task).to receive(:save_task_state)
        task.post_migration_callbacks
      end

      it 'task should not move successfully to target workspace run full pre and post migration callbacks when task_state_changed is false' do
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        allow_any_instance_of(Itil::ItTask).to receive_message_chain(:task_state, :changed?).and_return(false)
        expect(task).not_to receive(:save_task_state)
        task.post_migration_callbacks
      end

      it 'task should not move successfully to target workspace run full pre and post migration callbacks when task_state is nil' do
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        allow_any_instance_of(Itil::ItTask).to receive_message_chain(:task_state).and_return(nil)
        expect(task).not_to receive(:save_task_state)
        task.post_migration_callbacks
      end

      it 'task should move successfully to target workspace without callbacks' do
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        attributes = {workspace_id: @target_workspace.display_id}
        task.migrate(attributes, false)
        described_class.new.send(:transaction_callbacks, task)
        task.reload
        expect(task.workspace_id).to eq(@target_workspace.display_id)
      end

      it 'task should not move to target workspace if current user is nil' do
        User.reset_current_user
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'}).persist
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        migration = described_class.new(migrate_params(migration_rec, task))
        migration.migrate
        task.reload
        expect(task.workspace_id).to eq(@source_workspace.display_id)
        migration_rec.reload
        expect(migration_rec.status).to eq(4)
        @user.make_current
      end

      it 'task should not move if any internal error happens during movement' do
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        allow_any_instance_of(Workspace::TaskDataMigration).to receive(:move_entity).and_raise(StandardError)
        migration = described_class.new(migrate_params(migration_rec, task))
        migration.migrate
        task.reload
        expect(task.workspace_id).to eq(@source_workspace.display_id)
        migration_rec.reload
        expect(migration_rec.status).to eq(4)
      end

      it 'task should not move to target ws when migration status is stopped' do
        migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        DataMigrationStatus.new({'total': 1, 'job_id': 'sxv-khjsk-hkw21s'}).persist
        DataMigrationStatus.fetch.stop
        migration = described_class.new(migrate_params(migration_rec, task))
        migration.migrate
        task.reload
        expect(task.workspace_id).to eq(@source_workspace.display_id)
      end
    end

    context 'task with callbacks' do
      it 'should not trigger notification for task modification or activity update when via migration tools is true' do
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        attributes = {workspace_id: @target_workspace.display_id}
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Itil::ItTask).to receive(:via_ws_migration_tool?).and_return(true)
          task.migrate(attributes, true)
          task.reload
          expect(task.workspace_id).to eq(@target_workspace.display_id)
        end
      end

      it 'should trigger notification for task modification or activity update when via migration tools is false' do
        ticket = create_ticket({workspace_id: @source_workspace.display_id})
        task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
        attributes = {workspace_id: @target_workspace.display_id}
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          task.migrate(attributes, true)
          task.reload
          expect(task.workspace_id).to eq(@target_workspace.display_id)
          # expect(Sidekiq::Queues.jobs_by_worker['EmailDelivery'].count).to be(1)
        end
      end
    end
  end

  context '#prepare_for_move' do
    it 'should return group not exist error if target group is not present in mapping table' do
      clean_group_mappings
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      t_group = create_group(@account, {workspace_id: @target_workspace.display_id})
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: t_group.id}
                                       ]
                                     })
      t_group.destroy!
      ticket = create_ticket({workspace_id: @source_workspace.display_id}, @s_group)
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, group: @user, group_id: @s_group.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, task)
      expect(errors).to be_present
    end

    it 'should return agent group not exist in workspace if target_group is not present in target_workspace' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id})
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: 0}
                                       ]
                                     })
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, task)
      expect(errors).to be_present
    end

    it 'Even if agent is not part of target group mapping, task should be migrated without any errors if ticket is closed/resolved' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, status: 4})
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: 0}
                                       ]
                                     })
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id, status: 3})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, task)
      expect(errors).to be_empty
    end

    it 'should return agent is not member of error' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                       ]
                                     })
      @user.agent_groups.create(group_id: @s_group.id, observer: false, workspace_id: @source_workspace.display_id)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id}, @s_group)
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id, group_id: @s_group.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, task)
      expect(errors).to be_present
    end

    it 'Even if agent is not member of target workspace, task should be migrated without any errors if ticket is closed/resolved' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                       ]
                                     })
      @user.agent_groups.create(group_id: @s_group.id, observer: false, workspace_id: @source_workspace.display_id)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id, status: 4}, @s_group)
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id, group_id: @s_group.id, status: 3})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, task)
      expect(errors).to be_empty
    end

    it 'should not return agent is not member of error if mapping present' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                       ]
                                     })
      @user.agent_groups.create(group_id: @s_group.id, observer: false, workspace_id: @source_workspace.display_id)
      @user.agent_groups.create(group_id: @t_group.id, observer: false, workspace_id: @target_workspace.display_id)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id}, @s_group)
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, task)
      expect(errors).to be_empty
    end

    it 'should return true if task group id is blank' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                       ]
                                     })
      @user.agent_groups.create(group_id: @s_group.id, observer: false, workspace_id: @source_workspace.display_id)
      @user.agent_groups.create(group_id: @t_group.id, observer: false, workspace_id: @target_workspace.display_id)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id}, @s_group)
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, group_id: @s_group.id, owner_id: @user.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      res = data_migration.send(:agent_group_member?, task.owner_id, [])
      expect(res).to be_truthy
    end

    it 'should return true if agent_group_member? is success' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                       ]
                                     })
      @user.agent_groups.create(group_id: @s_group.id, observer: false, workspace_id: @source_workspace.display_id)
      @user.agent_groups.create(group_id: @t_group.id, observer: false, workspace_id: @target_workspace.display_id)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id}, @s_group)
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, group_id: @s_group.id, owner_id: @user.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      res = data_migration.send(:agent_group_member?, task.owner_id, @t_group.id)
      expect(res).to be_truthy
    end

    it 'should return false if agent group is not found in target ws' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                       ]
                                     })
      @user.agent_groups.create(group_id: @s_group.id, observer: false, workspace_id: @source_workspace.display_id)
      @user.agent_groups.create(group_id: @t_group.id, observer: false, workspace_id: @target_workspace.display_id)
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id}, @s_group)
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, group_id: @s_group.id, owner_id: @user.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      res = data_migration.send(:agent_group_member?, task.owner_id, @s_group.id)
      expect(res).to be_falsey
    end

    it 'should not return any error as deactivated agent' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                       ]
                                     })
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner: @user, owner_id: @user.id, group_id: @s_group.id})
      task.owner.deleted = true
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, task)
      expect(errors).to be_empty
    end

    it 'should not return any error ' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                       ]
                                     })
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner: @user, owner_id: @user.id, group_id: @s_group.id})
      task.owner.deleted = true
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, task)
      expect(errors).to be_empty
    end

    it 'should not return any error if prepare for move is success' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      clean_group_mappings
      create_data_migration_mappings({
                                       source_workspace_id: @source_workspace.display_id,
                                       target_workspace_id: @target_workspace.display_id,
                                       group_mappings: [
                                         {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                       ]
                                     })
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id, group_id: @s_group.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      _, errors = data_migration.send(:prepare_for_move, task)
      expect(errors).not_to include("does not exist in the mapping table")
    end

    it 'should return error when transaction_callbacks not successful' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id, group_id: @s_group.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      allow(Rails.logger).to receive(:error)
      expect(task).to receive(:final_transaction_callback).and_raise(StandardError.new("Something went wrong"))
      data_migration.send(:transaction_callbacks, task)
      expect(Rails.logger).to have_received(:error).with(/Is not successful with post transaction callbacks/)
    end
  end

  context '#move_entity' do
    it 'should move the task entity when callbacks are true' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      attributes = {workspace_id: @target_workspace.display_id}
      before_human_id, status, error = described_class.new.send(:move_entity, task, attributes, true)
      task.reload
      expect(before_human_id).to eq(task.human_display_id)
      expect(status).to eq(I18n.t('tools_migration.status.success'))
      expect(error).to be_empty
    end

    it 'should move the task entity when callbacks are false' do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      attributes = {workspace_id: @target_workspace.display_id}
      before_human_id, status, error = described_class.new.send(:move_entity, task, attributes, false)
      task.reload
      expect(before_human_id).to eq(task.human_display_id)
      expect(status).to eq(I18n.t('tools_migration.status.success'))
      expect(error).to be_empty
    end
  end

  context '#find_matching_group' do

    let(:group_mappings) { [ {'source_group_id' => @s_group.id, 'target_group_id' => @t_group.id} ] }
    let(:errors) { [] }

    before(:each) do
      clean_group_mappings
    end

    it "returns the target_group for matching source_group_id" do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id, group_id: @s_group.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:group_mappings).and_return(group_mappings)
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:target_workspace).and_return(@target_workspace)
      expect(Workspace::TaskDataMigration.new.send(:find_matching_group, task, errors)).to eq(@t_group)
      expect(errors).to be_empty
    end

    it "return errors when no matching source_group_id found" do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id, group_id: @s_group.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:group_mappings).and_return([])
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:target_workspace).and_return(@target_workspace)
      Workspace::TaskDataMigration.new.send(:find_matching_group, task, errors)
      expect(errors.first).to include("does not exist in the mapping table")
    end
  end

  context '#get_agent_id' do
    let(:errors) { [] }

    before(:each) do
      clean_group_mappings
    end

    it "returns the agent id when the owner's workspace is included in the target_workspace's workspace_ids without group" do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id, group_id: @s_group.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:target_workspace).and_return(@target_workspace)
      allow(task.owner).to receive(:workspace_ids).and_return([@target_workspace.display_id])
      expect(Workspace::TaskDataMigration.new.send(:get_agent_id, task, nil, errors)).to eq(task.owner.id)
      expect(errors).to be_empty
    end

    it "returns the agent id when the owner's workspace is included in the target_workspace's workspace_ids" do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id, group_id: @s_group.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:target_workspace).and_return(@target_workspace)
      allow(task.owner).to receive(:workspace_ids).and_return([])
      Workspace::TaskDataMigration.new.send(:get_agent_id, task, @t_group, errors)
      expect(errors.first).not_to be_empty
    end

    it "returns the agent id when the owner's workspace is included in the target_workspace's workspace_ids agent_group_member is false" do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id, group_id: @s_group.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:target_workspace).and_return(@target_workspace)
      allow(task.owner).to receive(:workspace_ids).and_return([@target_workspace.display_id])
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:agent_group_member?).and_return(false)
      expect { Workspace::TaskDataMigration.new.send(:get_agent_id, task, @t_group, errors) }.to change { errors.count }.by(1)
      expect(errors.first).to include("Agent Support isn't member of the group")
    end

    it "sets the owner_id attribute when owner_id is present" do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      allow(task.owner).to receive(:present?).and_return(true)
      allow(task.owner).to receive(:deactivated_user?).and_return(false)
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:target_workspace).and_return(@target_workspace)
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:get_agent_id).and_return(task.owner.id)
      attributes, errors = Workspace::TaskDataMigration.new.send(:prepare_for_move, task)
      expect(attributes[:owner_id]).to eq(task.owner.id)
      expect(errors).to be_empty
    end

    it "does not set the owner_id attribute when owner_id is not present" do
      migration_rec = create_data_migration({user: @user, source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id})
      ticket = create_ticket({workspace_id: @source_workspace.display_id, responder_id: @user.id})
      task = create_task({taskable_id: ticket.id, taskable_type: Helpdesk::Ticket.name, owner_id: @user.id})
      data_migration = described_class.new(migrate_params(migration_rec, task))
      data_migration.send(:initialize_params)
      allow(task.owner).to receive(:present?).and_return(true)
      allow(task.owner).to receive(:deactivated_user?).and_return(false)
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:target_workspace).and_return(@target_workspace)
      allow_any_instance_of(Workspace::TaskDataMigration).to receive(:get_agent_id).and_return(nil)
      attributes, errors = Workspace::TaskDataMigration.new.send(:prepare_for_move, task)
      expect(attributes.key?(:owner_id)).to be_falsey
      expect(errors).to be_empty
    end
  end

  context 'when joins method triggered conditions' do
    it 'include "itil_task_field_data" returns custom field joins' do
      all_conditions = ['itil_task_field_data']
      expected_joins = ['INNER JOIN itil_task_field_data ON itil_task_field_data.it_task_id = itil_tasks.id and  itil_task_field_data.account_id = itil_tasks.account_id ']
      expect(Task::Filters::CustomTaskFilter.new.get_joins(all_conditions)).to eq(expected_joins)
    end

    it 'do not include "itil_task_field_data" returns an empty array' do
      all_conditions = ['and itil_tasks.updated_at <= ? and deleted = ?']
      expected_joins = ['']
      expect(Task::Filters::CustomTaskFilter.new.get_joins(all_conditions)).to eq(expected_joins)
    end
  end

  private

  def setup_source_ws
    @global_ws = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
    @source_workspace = create_ws_with_ticket_field_mapping(({primary: true, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}))
    @source_workspace.make_current
    @source_workspace.ticket_fields.reload.all_custom_fields.destroy_all
    create_ticket_field_mapping(@account.id, {workspace_id: @source_workspace.display_id})
    Workspace.reset_current
  end

  def setup_target_ws
    @target_workspace = create_ws_with_ticket_field_mapping({primary: false, display_id: @source_workspace.display_id + 1})
    @target_workspace.make_current
    @target_workspace.ticket_fields.reload.all_custom_fields.destroy_all
    create_ticket_field_mapping(@account.id, {workspace_id: @target_workspace.display_id})
    Workspace.reset_current
  end

  def setup_groups
    @s_group = create_group(@account, {workspace_id: @source_workspace.display_id})
    @source_workspace.clear_workspace_groups_from_cache
    @t_group = create_group(@account, {workspace_id: @target_workspace.display_id})
    @target_workspace.clear_workspace_groups_from_cache
  end

  def migrate_params(migration_rec, task)
    {
      'source_workspace_id': @source_workspace.display_id,
      'target_workspace_id': @target_workspace.display_id,
      'module': 'task',
      'count': 1,
      'triggered_at': Time.zone.now.to_s,
      'filter': [
        {
          'condition': 'taskable_type',
          'operator': 'is',
          'value': 'Helpdesk::Ticket',
          'ff_name': 'default'
        },
        {
          'condition': 'workspace_id',
          'operator': 'is',
          'value': @source_workspace.display_id,
          'ff_name': 'default'
        },
        {
          'condition': 'status',
          'operator': 'is',
          'value': task.status,
          'ff_name': 'default'
        }
      ],
      'current_user_id': @user.id,
      'data_migration_id': migration_rec.id,
      'validate_response': { ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}],
                             service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp', field_diff: [{old_name: 'Location2', new_name: 'Region2'}, {old_name: 'city2', new_name: 'town2' }]}] }
    }
  end

  def setup_group_mappings
    create_data_migration_mappings({
                                     source_workspace_id: @source_workspace.display_id,
                                     target_workspace_id: @target_workspace.display_id,
                                     group_mappings: [
                                       {source_group_id: @s_group.id, target_group_id: @t_group.id}
                                     ]
                                   })
  end

  def clean_group_mappings
    @account.data_migration_mappings.where({source_workspace_id: @source_workspace.display_id, target_workspace_id: @target_workspace.display_id}).delete_all
  end
end
