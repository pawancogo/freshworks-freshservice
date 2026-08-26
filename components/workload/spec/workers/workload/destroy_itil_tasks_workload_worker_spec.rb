# frozen_string_literal: true
require 'spec_helper'

describe Workload::DestroyItilTasksWorkloadWorker do
  setup :activate_authlogic
  include Itil::ChangeHelper
  include Itil::ItilModuleHelper

  let(:module_class) { 'Itil::Change' }

  let(:taskable_change) { send('create_change') }

  let(:planned_task) { create_task(taskable_id: taskable_change.id, taskable_type: module_class, user_id: @agent.id, owner_id: @agent.id, planned_start_date: Time.zone.now, planned_end_date: 7.business_days.from_now, planned_effort: 100, sync_wlm: true, skip_validation: true) }

  it 'should detroy workload data of itil tasks', focus: true do
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    task = planned_task
    resource_calendar_args = {
      entity_id: task.taskable.id,
      entity_type: 'Itil::Change'
    }
    task.taskable.update(deleted: true)
    Workload::RestoreItilTasksWorkloadWorker.new.perform(resource_calendar_args)
    Workload::DestroyItilTasksWorkloadWorker.new.perform(resource_calendar_args)
    expect(ResourceCalendar.where(entity_id: task.id, entity_type: 'Itil::ItTask').present?).to be(false)
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
  end
end
