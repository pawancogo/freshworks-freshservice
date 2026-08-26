# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::TaskWfExecutionUtil, type: :helper do
  include TicketHelper
  include Itil::ItilModuleHelper
  include ::Ticket::TicketTaskTestHelper
  include Va::Util

  before_all do
    @account = @account.make_current
  end

  context 'Save task via Task Automator' do
    include FormFieldTestHelper
    def create_custom_fields
      delete_custom_fields
      [:date, :decimal, :boolean].each { |type| create_custom_field(type) }
      create_custom_field(:string, { column_name: 'cf_blob01' })
      create_custom_field(:text, { column_name: 'cf_blob02' })
      create_custom_field(:dropdown, { name: 'cf_new_test_dropdown1', column_name: 'cf_number01', label: 'New Test Dropdown1', choices: [{id: 1, value: Faker::Name.name, position: 1}, {id: 2, value: Faker::Name.name, position: 2}] })
      create_custom_field(:dropdown, { name: 'cf_new_test_dropdown2', column_name: 'cf_number02', label: 'New Test Dropdown2', choices: [{id: 1, value: Faker::Name.name, position: 1}, {id: 2, value: Faker::Name.name, position: 2}] })
      create_custom_field(:bigint, { name: 'cf_number_field1', label: 'Number Field 1', column_name: 'cf_bigint01' })
      create_custom_field(:bigint, { name: 'cf_number_field2', label: 'Number Field 2', column_name: 'cf_bigint02' })
    end

    def task_form_setup
      Account.current.ticket_task_form.destroy if Account.current.ticket_task_form
      ticket_task_form = Account.current.build_ticket_task_form(name: 'Ticket Task Form'.freeze, fields: FormService::ItTaskFields.get_default_fields)
      ticket_task_form.save!
    end

    def form
      Account.current.ticket_task_form
    end

    def field_class
      Itil::ItTaskFormField
    end

    before_all do
      task_form_setup
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:formserv_upgrade_enabled_for_ticket_task?).and_return(false)
      allow_any_instance_of(Account).to receive(:task_esm_custom_fields_read?).and_return(false)
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      create_custom_fields
      Workspace.primary_workspace.make_current
    end

    it 'Should update the task when custom fields are passed' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      ticket = create_ticket
      task = create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: ticket.display_id, custom_fields: {cf_number_field2: 1234567, cf_new_test_dropdown2: 1}})
      task.reload
      task.due_date = Time.zone.now + 1.day
      task.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]
      task.flexifield.cf_number01 = '2'
      task.flexifield.cf_number02 = '12345'
      task.flexifield.cf_bigint01 = '12345'
      task.flexifield.cf_bigint02 = nil
      task.flexifield_1.blob = {"cf_blob01" => 'test_text'}
      Thread.current[:"va_action_#{task.id}_#{@account.id}"] = true
      save_task(task)
      task.reload
      expect(task.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
      expect(task.flexifield.cf_number01).to eq(2)
      expect(task.flexifield.cf_number02).to be_nil
      expect(task.flexifield.cf_bigint01).to eq(12345)
      expect(task.flexifield.cf_bigint02).to be_nil
      expect(task.flexifield_1.cf_blob01).to eq('test_text')
    ensure
      create_priority_matrix.destroy
    end

    it 'Should update the task when custom fields are not passed' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      ticket = create_ticket
      task = create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: ticket.display_id})
      task.due_date = Time.zone.now + 1.day
      task.planned_effort = 60
      taskable_system_changes = [{
        automation: {
          type: 'WFA',
        },
        rule: {
          id: 123,
          name: 'Workflow 1',
          properties: {
            current_event_name: 'Update task'
          },
          changes: {
            properties: {
              title: task.title,
              display_id: task.display_id
            },
            update_task: {
              status: [1, 3]
            }
          }
        }
      }]
      task.taskable_system_changes = taskable_system_changes
      task.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]
      Thread.current[:"va_action_#{task.id}_#{@account.id}"] = true
      save_task(task)
      task.reload
      expect(task.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
    ensure
      create_priority_matrix.destroy
    end

    it 'Should update the task when inactive custom fields are present' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      ticket = create_ticket
      task = create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: ticket.display_id})
      task.flexifield.cf_number01 = '2'
      task.flexifield.cf_number02 = '12345'
      task.flexifield.cf_bigint01 = '12345'
      allow_any_instance_of(Itil::ItTaskForm).to receive(:active_custom_fields).and_return([])
      task.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]
      Thread.current[:"va_action_#{task.id}_#{@account.id}"] = true
      save_task(task)
      task.reload
      expect(task.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
    ensure
      create_priority_matrix.destroy
    end

    it 'Should not update the task when there are validation errors' do
      create_priority_matrix = PriorityMatrix.create(priority_values: TicketConstants::URGENCY_IMPACT_VALUES, enabled: true)
      ticket = create_ticket
      task = create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: ticket.display_id})
      create_custom_field(:bigint, { name: 'cf_number_field2', label: 'Number Field 2', column_name: 'cf_bigint02', required: true, field_options: {required_for_create: true, required_for_closure: true} })
      task.reload
      task.due_date = Time.zone.now + 1.day
      task.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]
      task.flexifield.cf_number01 = '2'
      task.flexifield.cf_number02 = '12345'
      task.flexifield.cf_bigint01 = '12345'
      Thread.current[:"va_action_#{task.id}_#{@account.id}"] = true
      save_task(task)
      task.reload
      expect(task.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open])
      expect(task.flexifield.cf_number01).to be_nil
      expect(task.flexifield.cf_number02).to be_nil
      expect(task.flexifield.cf_bigint01).to be_nil
    ensure
      create_priority_matrix.destroy
    end

    it 'Should update the multiple task changes' do
      ticket = create_ticket
      task = create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: ticket.display_id})
      task.due_date = Time.zone.now + 1.day
      task.planned_effort = 60
      taskable_system_changes = [{automation: {type: 'WFA'}, rule: {id: 123, name: 'Workflow 1', properties: {current_event_name: 'Update task'}, changes: {properties: {title: task.title, display_id: task.display_id}, update_task: {status: [1, 3]}}}}, {automation: {type: 'WFA'}, rule: {id: 4, name: 'Task Workflow update', workspace_id: 2, properties: {current_event_name: 'Task is created'}, changes: {update_task: {status: {id: '2', name: 'inprogress'}}, properties: {title: 'Test creation', display_id: 'TSK-18'}}}}]
      task.taskable_system_changes = taskable_system_changes
      task.status = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress]
      Thread.current[:"va_action_#{task.id}_#{@account.id}"] = true
      save_task(task)
      task.reload
      expect(task.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
      expect(task.display_id).to eq(2)
    end

    it 'removes skipped fields and adds dependency info if conditions are met' do
      ticket = create_ticket
      task = create_task(taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: ticket.display_id)
      task.taskable_system_changes = [{ rule: { changes: { update_task: { status: [1, 2], planned_effort: 3600 } } } }]
      result = OpenStruct.new(item: OpenStruct.new(is_dependent_task: true, has_dependent_tasks: false), options: { update_skipped_fields: [:planned_effort] })
      taskable_double = double('Taskable')
      allow(taskable_double).to receive(:system_changes=)
      allow(task).to receive(:taskable).and_return(taskable_double)
      allow(task).to receive_message_chain(:taskable, :task_dependency, :finish_to_start_dependency?).and_return(true)
      set_taskable_system_changes(task, result)
      updated = task.taskable_system_changes.first
      expect(updated[:rule][:changes][:update_task]).not_to have_key(:planned_effort)
      expect(updated[:rule][:changes][:update_task][:is_dependent_task]).to eq(true)
      expect(updated[:rule][:changes][:update_task][:has_dependent_tasks]).to eq(false)
    end

    it 'does not modify system_changes if finish_to_start_dependency? is not present' do
      ticket = create_ticket
      task = create_task(taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: ticket.display_id)
      task.taskable_system_changes = [{ rule: { changes: { update_task: { status: [1, 2], planned_effort: 3600 } } } }]
      result = OpenStruct.new(item: OpenStruct.new(is_dependent_task: true, has_dependent_tasks: false), options: { update_skipped_fields: [:planned_effort] })
      taskable_double = double('Taskable')
      allow(taskable_double).to receive(:system_changes=)
      allow(taskable_double).to receive(:task_dependency).and_return(nil)
      allow(task).to receive(:taskable).and_return(taskable_double)
      set_taskable_system_changes(task, result)
      updated = task.taskable_system_changes.first
      expect(updated[:rule][:changes][:update_task]).not_to have_key(:planned_effort)
      expect(updated[:rule][:changes][:update_task]).not_to have_key(:is_dependent_task)
      expect(updated[:rule][:changes][:update_task]).not_to have_key(:has_dependent_tasks)
    end

    it 'handles when update_task is not present in system_changes' do
      ticket = create_ticket
      task = create_task(taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: ticket.display_id)
      task.taskable_system_changes = [{rule: {changes: {}}}]
      result = OpenStruct.new(item: OpenStruct.new(is_dependent_task: true, has_dependent_tasks: false), options: { update_skipped_fields: [:planned_effort] })
      taskable_double = double('Taskable')
      allow(taskable_double).to receive(:system_changes=)
      allow(task).to receive(:taskable).and_return(taskable_double)
      allow(taskable_double).to receive(:task_dependency).and_return(nil)
      set_taskable_system_changes(task, result)
      updated = task.taskable_system_changes.first
      expect(updated[:rule][:changes]).not_to have_key(:update_task)
    end
  end
end
