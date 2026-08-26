# frozen_string_literal: true
require 'spec_helper'

describe 'Workflow related methods tests' do
  include Itil::BoLegoHelper
  include WorkflowsHelper
  include Itil::ChangeHelper
  include Cmdb::CmdbTestHelper

  it 'NestedField handler should use correct key for CO category condition' do
    obj = { '60001' => { 'category' => { 'nested_fields' => { 'category_dd1_value' => 'Hardware' } },
      'category_dd1' => '1', 'category_dd2' => '2', 'category_dd3' => '3' } }
    condition = RuleEngine::Condition.new({ name: 'condition', operator: 'is_empty' })
    rule_hash = { name: 'dummy', parent_type: 'reader', is_enhanced_reader_field: 'true', operator: 'is_empty', evaluate_on: '60001' }
    test_instance = Va::Handlers::NestedField.new(condition, rule_hash)

    category_output = test_instance.send(:get_value, obj, 'category')
    sub_category_output = test_instance.send(:get_value, obj, 'category_dd2')
    item_category_output = test_instance.send(:get_value, obj, 'category_dd3')

    expect(category_output).to eq('1')
    expect(sub_category_output).to eq('2')
    expect(item_category_output).to eq('3')
  end

  it '#meta_values should add metadata to each reader field condition' do
    test_instance = Object.new.extend(Va::WfAutomationDefinition)
    local_ent_data = dummy_lego_entity_data(
      form_options: { 'fs_identity_fields' => 'identity' }
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
      dummy_entity_records_data(
        data: { 'bo_display_id' => 1, 'identity' => 'dummy_id_text' }
      )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_records_data.first['entity_id'].to_i
    )
    filter_hash = {
      any: [
        { evaluate_on: '60001', lookup_type: 'custom_object',
          is_enhanced_reader_field: 'true', bo_id: '1', name: 'custom_object_lookup',
          parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1 - Read from ReaderNode',
          multilevel_label: 'R1.custom_object_lookup', operator: 'includes', value: ['1'], field_type: 'custom_lookup_bigint' },
        { evaluate_on: '60001', lookup_type: 'owner_id',
          is_enhanced_reader_field: 'true', name: 'agents_lookup',
          parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1 - Read from ReaderNode',
          multilevel_label: 'R1.agents_lookup', operator: 'includes', value: [Account.current.agents.first.user_id], field_type: 'custom_lookup_bigint' } ] }

    allow(test_instance).to receive(:current_account).and_return(Account.current)
    allow(test_instance).to receive(:load_bo).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)

    test_instance.send(:meta_values, filter_hash, :condition)

    custom_object_condition = filter_hash[:any].first
    agent_condition = filter_hash[:any].last
    expect(custom_object_condition[:meta_data].present?).to eq(true)
    expect(agent_condition[:meta_data].present?).to eq(true)
  end

  it '#meta_values should add metadata to reader node' do
    test_instance = Object.new.extend(Va::WfAutomationDefinition)
    filter_hash = {
      all: [
        { name: 'items', operator: 'is', value: Account.current.catalog_items.first.id,
          field_type: 'custom_dropdown', lookup_type: 'requested_catalog_items' } ],
      evaluate_on: 14, order_by: 'ASC', sort_by: 'bo_created_at',
      evaluate_type: 'custom_objects', label_id: '1' }
    allow(test_instance).to receive(:current_account).and_return(Account.current)

    test_instance.send(:meta_values, filter_hash, :reader)

    expect(filter_hash.dig(:meta_data, 'items').present?).to eq(true)
  end

  it 'ScheduleData should correctly compute one time schedule' do
    data = {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 15}
    sd = Workflow::ScheduleData.new(data)

    expect(sd.recurrance_for_kairos.is_a?(Hash) && sd.recurrance_for_kairos.blank?).to eq(true)
    expect(sd.next_occurrence.strftime('%H')).to eq('22')
    expect(sd.next_occurrence.strftime('%M')).to eq('15')
    expect(sd.next_occurrence.strftime('%d')).to eq('21')
    expect(sd.next_occurrence.strftime('%^B')).to eq('APRIL')
    expect(sd.type).to eq(10004)
  end

  it 'ScheduleData should correctly compute daily schedule' do
    data = {'timezone' => 'Chennai', 'type' => 10001, 'hour' => 15, 'minute' => 0}
    sd = Workflow::ScheduleData.new(data)

    expect(sd.recurrance_for_kairos.dig(:recurring, :cron)).to eq('0 15 * * *')
    expect(sd.next_occurrence.strftime('%H')).to eq('15')
    expect(sd.next_occurrence.strftime('%M')).to eq('00')
  end

  it 'ScheduleData should correctly compute weekly schedule' do
    data = {'timezone' => 'Chennai', 'weekdays' => [2, 3, 6], 'type' => 10002, 'hour' => 1, 'minute' => 0}
    sd = Workflow::ScheduleData.new(data)

    expect(sd.recurrance_for_kairos.dig(:recurring, :cron)).to eq('0 1 * * 2,3,6')
    expect([2, 3, 6].include?(sd.next_occurrence.wday)).to eq(true)
  end

  it 'ScheduleData should correctly compute monthly schedule' do
    data = {'timezone' => 'Chennai', 'months' => [3, 5, 8], 'type' => 10003, 'date' => 5, 'hour' => 15, 'minute' => 0}
    sd = Workflow::ScheduleData.new(data)

    expect(sd.recurrance_for_kairos.dig(:recurring, :cron)).to eq('0 15 5 3,5,8 *')
    expect([3, 5, 8].include?(sd.next_occurrence.month)).to eq(true)
  end

  it 'ScheduleData should should render correct index information for one time schedule' do
    data = {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 15}
    sd = Workflow::ScheduleData.new(data)
    info = sd.index_list_info

    expect(info[:show_recurring]).to eq(false)
  end

  it 'ScheduleData should should render correct index information for daily schedule' do
    data = {'timezone' => 'Chennai', 'type' => 10001, 'hour' => 15, 'minute' => 0}
    sd = Workflow::ScheduleData.new(data)
    info = sd.index_list_info

    expect(info[:show_recurring]).to eq(false)
    expect(info[:recurs_on_html].blank?).to eq(true)
  end

  it 'ScheduleData should should render correct index information for weekly schedule' do
    data = {'timezone' => 'Chennai', 'weekdays' => [2, 3, 6], 'type' => 10002, 'hour' => 1, 'minute' => 0}
    sd = Workflow::ScheduleData.new(data)
    info = sd.index_list_info

    expect(info[:show_recurring]).to eq(true)
    expect(info[:recurs_on_html].blank?).to eq(false)
  end

  it 'ScheduleData should should render correct index information for monthly schedule' do
    data = {'timezone' => 'Chennai', 'months' => [3, 5, 8], 'type' => 10003, 'date' => 5, 'hour' => 15, 'minute' => 0}
    sd = Workflow::ScheduleData.new(data)
    info = sd.index_list_info

    expect(info[:show_recurring]).to eq(true)
    expect(info[:recurs_on_html].blank?).to eq(false)
  end

  it 'KairosWrapper should not enqueue with invalid params' do
    expect(KairosWrapper.enque_job({partition: KairosWrapper::LOW_RPM})).to eq(nil)
  end

  it 'KairosWrapper should not dequeue with invalid params' do
    expect(KairosWrapper.deque_job({partition: KairosWrapper::LOW_RPM})).to eq(nil)
  end

  it 'Base Recurrence should raise exception on unimplemented methods' do
    data = {'timezone' => 'Chennai', 'weekdays' => [2, 3, 6], 'type' => 10002, 'hour' => 1, 'minute' => 0}
    sd = Workflow::ScheduleData.new(data)

    expect { Workflow::Recurrence::Base.new(sd).recurrence_rule }.to raise_error(NotImplementedError)
    expect { Workflow::Recurrence::Base.new(sd).index_list_info }.to raise_error(NotImplementedError)
    expect { Workflow::Recurrence::Base.new(sd).cron_expression }.to raise_error(NotImplementedError)
  end

  it 'update_schedule should not add error on successful enqueue' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:changes).and_return(HashWithIndifferentAccess.new(data: []))
    allow(KairosWrapper).to receive(:enque_job).and_return(true)

    res = se.update_schedule
    expect(res).to eq(true)
    expect(se.errors.messages.empty?).to eq(true)

    wf.delete
    se.delete
  end

  it 'update_schedule should add error on unsuccessful enqueue' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    expect(KairosWrapper).to receive(:enque_job).and_raise(RestClient::BadRequest).exactly(3).times
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:changes).and_return(HashWithIndifferentAccess.new(data: []))

    res = se.update_schedule
    expect(res).to eq(false)
    expect(se.errors.full_messages.include?('kairos_request_failed')).to eq(true)

    wf.delete
    se.delete
  end

  it 'update_schedule should add error on exception' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    expect_any_instance_of(Workflow::ScheduleData).to receive(:next_occurrence).and_raise(StandardError)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:changes).and_return(HashWithIndifferentAccess.new(data: []))

    res = se.update_schedule
    expect(res).to eq(false)
    expect(se.errors.full_messages.include?('kairos_request_failed')).to eq(true)

    wf.delete
    se.delete
  end

  it 'remove_schedule should not add error on successful dequeue' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    allow(KairosWrapper).to receive(:deque_job).and_return(true)

    res = se.remove_schedule
    expect(res).to eq(true)
    expect(se.errors.messages.empty?).to eq(true)

    wf.delete
    se.delete
  end

  it 'remove_schedule should add error on unsuccessful dequeue' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    expect(KairosWrapper).to receive(:deque_job).and_raise(RestClient::BadRequest).exactly(3).times

    res = se.remove_schedule
    expect(res).to eq(false)
    expect(se.errors.full_messages.include?('kairos_request_failed')).to eq(true)

    wf.delete
    se.delete
  end

  it 'remove_schedule should add error on exception' do

    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    expect_any_instance_of(Workflow::ScheduleData).to receive(:type).and_raise(StandardError)

    res = se.remove_schedule
    expect(res).to eq(false)
    expect(se.errors.full_messages.include?('kairos_request_failed')).to eq(true)

    wf.delete
    se.delete
  end

  it 'fetch_kairos_schedule should fetch schedule' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    kr = OpenStruct.new(body: {'schedule_time' => Time.now.iso8601}.to_json)
    allow(RestClient::Request).to receive(:execute).and_return(kr)

    res = se.fetch_kairos_schedule
    expect(res.key?('schedule_time')).to eq(true)

    wf.delete
    se.delete
  end

  it 'WorkflowHandler should sync scheudles when only workflow status is changed' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 2)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    test_instance = Sandbox::Callback::WorkflowHandler.new
    test_instance.instance_variable_set('@operation', :modified)
    test_instance.instance_variable_set('@workflow', wf)
    test_instance.instance_variable_set('@workflow_events_data', {})

    allow_any_instance_of(Workflow::WfBase).to receive(:trigger_sb_central_changes).and_return(nil)
    allow_any_instance_of(Workflow::WfBase).to receive(:model_changes).and_return(HashWithIndifferentAccess.new(status: [1, 2]))
    allow(test_instance).to receive(:sync_schedule_workflow_event).and_return(nil)
    allow(test_instance).to receive(:unbind_event_form_module_data).and_return(nil)
    allow(test_instance).to receive(:reindex_main_event).and_return(nil)
    allow(test_instance).to receive(:update_workflow_index).and_return(nil)

    expect_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)

    test_instance.perform_post_sync_callbacks

    wf.delete
    se.delete
  end

  it 'WorkflowHandler should sync scheudles when schedule event is changed' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    wf_e_data = {
      se.id => {
        modified: {
          label: ['Run once on the 11 May, 2022 at 08:00 PM', 'Run monthly on the 5th at 07:15 PM'],
          data: [
            {schedule_data: {timezone: 'Chennai', type: 10004, date: 11, month: 5, year: 2022, hour: 20, minute: 0}},
            {schedule_data: {timezone: 'Chennai', months: [3, 4, 5], type: 10003, date: 5, hour: 19, minute: 15}}
          ]
        }
      }
    }

    test_instance = Sandbox::Callback::WorkflowHandler.new
    test_instance.instance_variable_set('@operation', :modified)
    test_instance.instance_variable_set('@workflow', wf)
    test_instance.instance_variable_set('@workflow_events_data', wf_e_data)

    allow_any_instance_of(Workflow::WfBase).to receive(:trigger_sb_central_changes).and_return(nil)
    allow(test_instance).to receive(:sync_schedule_workflow).and_return(nil)
    allow(test_instance).to receive(:unbind_event_form_module_data).and_return(nil)
    allow(test_instance).to receive(:reindex_main_event).and_return(nil)
    allow(test_instance).to receive(:update_workflow_index).and_return(nil)

    expect_any_instance_of(Workflow::WorkflowEvent).to receive(:add_kairos_schedule).and_return(true)

    test_instance.perform_post_sync_callbacks

    wf.delete
    se.delete
  end

  it 'sync_schedule_by_event_operation should add / remove schedule based on operation' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    test_instance = Sandbox::Callback::WorkflowHandler.new

    expect_any_instance_of(Workflow::WorkflowEvent).to receive(:add_kairos_schedule).and_return(true)
    test_instance.send(:sync_schedule_by_event_operation, se, wf, :added, wf)

    expect_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)
    test_instance.send(:sync_schedule_by_event_operation, se, wf, :deleted, wf)

    wf.delete
    se.delete
  end

  describe 'sync_schedule_workflow_event' do
    let(:workflow) do
      wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
      wf.safe_send(:update_column, :workflow_type, 10004)
      wf.safe_send(:update_column, :status, 1)
      wf.reload
    end
    let(:scheduled_event) do
      se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, workflow.id)
      se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
      se.reload
    end
    let(:test_instance) { Sandbox::Callback::WorkflowHandler.new }
    it 'should add schedule if operation is added' do
      workflow_events_data = {
        scheduled_event.id => { added: scheduled_event.attributes }
      }
      test_instance.instance_variable_set(:@workflow_events_data, workflow_events_data)
      test_instance.instance_variable_set(:@workflow, workflow)
      import_mapper_info = { Workflow::WorkflowEvent.name.to_sym => { scheduled_event.id => scheduled_event.id }}
      test_instance.instance_variable_set(:@import_mapper_info, import_mapper_info)

      expect_any_instance_of(Workflow::WorkflowEvent).to receive(:add_kairos_schedule).and_return(true)
      test_instance.send(:sync_schedule_workflow_event)
    end
    it 'should add schedule if operation is modified & workflow is active' do
      workflow_events_data = {
        scheduled_event.id => { modified: scheduled_event.attributes }
      }
      test_instance.instance_variable_set(:@workflow_events_data, workflow_events_data)
      test_instance.instance_variable_set(:@workflow, workflow)
      import_mapper_info = { Workflow::WorkflowEvent.name.to_sym => { scheduled_event.id => scheduled_event.id }}
      test_instance.instance_variable_set(:@import_mapper_info, import_mapper_info)

      expect_any_instance_of(Workflow::WorkflowEvent).to receive(:add_kairos_schedule).and_return(true)
      test_instance.send(:sync_schedule_workflow_event)
    end
    it 'should delete schedule if operation is modified & workflow is not active' do
      workflow.safe_send(:update_column, :status, Workflow::STATES[:inactive])
      allow(workflow).to receive(:model_changes).and_return({ 'status' => [Workflow::STATES[:active], Workflow::STATES[:inactive]]})
      workflow_events_data = {
        scheduled_event.id => { modified: scheduled_event.attributes }
      }
      test_instance.instance_variable_set(:@workflow_events_data, workflow_events_data)
      test_instance.instance_variable_set(:@workflow, workflow)
      import_mapper_info = { Workflow::WorkflowEvent.name.to_sym => { scheduled_event.id => scheduled_event.id }}
      test_instance.instance_variable_set(:@import_mapper_info, import_mapper_info)

      expect_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)
      test_instance.send(:sync_schedule_workflow_event)
    end
    it 'should delete schedule if operation is deleted' do
      workflow_events_data = {
        scheduled_event.id => { deleted: scheduled_event.attributes }
      }
      test_instance.instance_variable_set(:@workflow_events_data, workflow_events_data)
      test_instance.instance_variable_set(:@workflow, workflow)
      import_mapper_info = { Workflow::WorkflowEvent.name.to_sym => { scheduled_event.id => scheduled_event.id }}
      test_instance.instance_variable_set(:@import_mapper_info, import_mapper_info)

      expect_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)
      test_instance.send(:sync_schedule_workflow_event)
    end
    it 'should not call add/delete schedule if event is not main event' do
      scheduled_event.safe_send(:update_column, :wf_node, 2)
      workflow_events_data = {
        scheduled_event.id => { added: scheduled_event.attributes }
      }
      test_instance.instance_variable_set(:@workflow_events_data, workflow_events_data)
      test_instance.instance_variable_set(:@workflow, workflow)
      import_mapper_info = { Workflow::WorkflowEvent.name.to_sym => { scheduled_event.id => scheduled_event.id }}
      test_instance.instance_variable_set(:@import_mapper_info, import_mapper_info)

      expect_any_instance_of(Workflow::WorkflowEvent).not_to receive(:add_kairos_schedule)
      expect_any_instance_of(Workflow::WorkflowEvent).not_to receive(:remove_kairos_schedule)
      test_instance.send(:sync_schedule_workflow_event)
    end
    it 'should not call add/delete schedule if workflow is not scheduled' do
      workflow.safe_send(:update_column, :workflow_type, nil)
      workflow_events_data = {
        scheduled_event.id => { added: scheduled_event.attributes }
      }
      test_instance.instance_variable_set(:@workflow_events_data, workflow_events_data)
      test_instance.instance_variable_set(:@workflow, workflow)
      import_mapper_info = { Workflow::WorkflowEvent.name.to_sym => { scheduled_event.id => scheduled_event.id }}
      test_instance.instance_variable_set(:@import_mapper_info, import_mapper_info)

      expect_any_instance_of(Workflow::WorkflowEvent).not_to receive(:add_kairos_schedule)
      expect_any_instance_of(Workflow::WorkflowEvent).not_to receive(:remove_kairos_schedule)
      test_instance.send(:sync_schedule_workflow_event)
    end
    it 'should raise workflow_schedule_sync_failed error if adding/removing schedule returns false(in case of any error in kairos)' do
      workflow_events_data = {
        scheduled_event.id => { modified: scheduled_event.attributes }
      }
      test_instance.instance_variable_set(:@workflow_events_data, workflow_events_data)
      test_instance.instance_variable_set(:@workflow, workflow)
      import_mapper_info = { Workflow::WorkflowEvent.name.to_sym => { scheduled_event.id => scheduled_event.id }}
      allow(test_instance).to receive(:sync_schedule_by_event_operation).and_return(false)
      test_instance.instance_variable_set(:@import_mapper_info, import_mapper_info)
      expect { test_instance.send(:sync_schedule_workflow_event) }.to raise_error(StandardError, 'workflow_schedule_sync_failed')
    end
  end

  it 'PostMigrationHelper should create schedules in sandbox during sandbox creation' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    expect_any_instance_of(Workflow::WorkflowEvent).to receive(:add_kairos_schedule).and_return(true)

    test_instance = Object.new.extend(Sandbox::PostMigrationHelper)
    allow_any_instance_of(Workflow::WfBase.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:all_scheduled_workflows).and_return([wf])
    test_instance.safe_send(:create_workflow_schedules, @account)

    wf.delete
    se.delete

  end

  it 'Schedule event update should handle recurring and non recurring types' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10001, 'hour' => 15, 'minute' => 0}})
    se.reload

    se.data = {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 15}}

    expect_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)
    se.safe_send(:handle_rec_non_rec_sch)

    wf.delete
    se.delete
  end

  it 'Event central methods should capture timezone changes' do
    test_instance = Object.new.extend(Itil::WorkflowEventCentralMethods)
    changes = {
      module_type: :ticket,
      data: [
        {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 15}},
        {schedule_data: {'timezone' => 'Tokyo', 'type' => 10001, 'hour' => 15, 'minute' => 0}}
      ],
      label: %w(once daily)
    }
    output = test_instance.safe_send(:parse_model_changes, changes.with_indifferent_access)

    expect(output.key?(:name)).to eq(true)
    expect(output.key?(:schedule)).to eq(true)
  end

  it 'Schedules should be deleted during account destory' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    se = create_event({wf_node: 1, label: Faker::Lorem.characters(number: 20), flow: {}}, wf.id)
    se.safe_send(:update_column, :data, {schedule_data: {'timezone' => 'Chennai', 'type' => 10004, 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0}})
    se.reload

    expect_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(true)

    test_instance = Object.new.extend(FreshdeskCore::Model)
    allow_any_instance_of(Workflow::WfBase.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:all_scheduled_workflows).and_return([wf])
    test_instance.safe_send(:remove_workflow_schedules, @account)

    wf.delete
    se.delete
  end

  it 'Schedules delete should skip invalid events' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload

    expect_any_instance_of(Workflow::WorkflowEvent).not_to receive(:remove_kairos_schedule)

    test_instance = Object.new.extend(FreshdeskCore::Model)
    allow_any_instance_of(Workflow::WfBase.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:all_scheduled_workflows).and_return([wf])
    test_instance.safe_send(:remove_workflow_schedules, @account)

    wf.delete
  end

  it 'Event node transformer should record schedule timezone changes' do

    test_instance = Object.new.extend(ActivitiesLog::Transformers::Modules::EventNodesTransformer)
    sub_conts = []

    test_instance.instance_variable_set('@humanized_changes', {sub_contents: sub_conts})

    test_instance.instance_variable_set('@changes', {schedule: { timezone: %w(Chennai Tokyo) }})
    test_instance.safe_send(:transform_changes_for_event)
    test_instance.instance_variable_set('@changes', {schedule: { timezone: [nil, 'Tokyo'] }})
    test_instance.safe_send(:transform_changes_for_event)

    expect(sub_conts.size).to eq(2)

  end

  it 'should execute meta_data_lookup_fields properly for right data' do
    wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
    wf_automation_obj.safe_send(:meta_data_lookup_fields, { schedule_data: {} }, :ticket)
    result = wf_automation_obj.safe_send(:meta_data_lookup_fields, {  actions: [] }, :ticket)
    expect(result.nil?).to eq(false)
  end

  it 'should execute meta_data_lookup_fields_ws properly for right data' do
    workspace = @account.workspaces.primary_workspace
    wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
    result = wf_automation_obj.safe_send(:meta_data_lookup_fields_ws, workspace, { actions: [] }, :ticket)
    expect(result.nil?).to eq(false)
  end

  it 'should execute meta_data_lookup_fields properly with invalid lookup_data' do
    wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
    allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
    action_hash = [{ name: 'lf_dummy_field', field_type: 'custom_lookup', setter: "update_to_lf", value: "1" }]
    result = wf_automation_obj.safe_send(:meta_data_lookup_fields, { actions: action_hash }, :change)
    expect(result.blank?).to be_falsey
    expect(result[0]).to be_nil
  end

  it 'should execute meta_data_lookup_fields_ws with right lookup field data' do
    workspace = @account.workspaces.primary_workspace
    wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
    lookup_field = create_change_lookup_field
    multi_lookup_field = create_change_multi_lookup_field
    action_hash = [
      { name: lookup_field.column_name, field_type: lookup_field.field_type, setter: "update_to_lf", value: "1" },
      { name: multi_lookup_field.column_name, field_type: multi_lookup_field.field_type, setter: "update_to_lf", value: "1" }
    ]
    result = wf_automation_obj.safe_send(:meta_data_lookup_fields_ws, workspace, { actions: action_hash }, :change)
    expect(result.blank?).to be_falsey
    result.each do |res|
      expect(res.first[:id]).to be_eql(1)
    end
  end

  it 'should execute meta_data_lookup_fields with asset lookup field data' do
    wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
    allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
    lookup_field = create_ci_type_field({name: 'lf_custom_field', ci_type_id: "#{@account.ci_types.hardware.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_0_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": '3', "conditions": []}, required: true})
    action_hash = [
      { name: lookup_field.name, field_type: lookup_field.field_type, setter: "update_to_lf", value: "1" }
    ]
    result = wf_automation_obj.safe_send(:meta_data_lookup_fields, { actions: action_hash }, :asset)
    expect(result.blank?).to be_falsey
    result.each do |res|
      expect(res.first[:id]).to be_eql(1)
    end
  end

  it 'should execute meta_data_lookup_fields_ws properly with invalid lookup_data' do
    workspace = @account.workspaces.primary_workspace
    wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
    action_hash = [{ name: 'lf_dummy_field', field_type: 'custom_lookup', setter: "update_to_lf", value: "1" }]
    result = wf_automation_obj.safe_send(:meta_data_lookup_fields_ws, workspace, { actions: action_hash }, :change)
    expect(result.blank?).to be_falsey
    expect(result[0]).to be_nil
  end

  it 'should check for init data being populated properly with blank values' do
    workspace = @account.workspaces.primary_workspace
    wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
    lookup_field = create_change_lookup_field
    action_hash = [{ name: lookup_field.column_name, field_type: lookup_field.field_type, setter: "update_to_lf", value: ['1', '--'] }]
    result = wf_automation_obj.safe_send(:meta_data_lookup_fields_ws, workspace, { actions: action_hash }, :change)
    expect(result.blank?).to be_falsey
    expect(result[0].first[:id]).to be_eql(1)
    expect(result[0].last[:id]).to be_eql('--')
  end

  it 'should test bucketed scoper, remove_workflow_schedules, add_kairos_schedule and create_workflow_schedules method for scheduled workflow' do
    @account.workflows.destroy_all

    wf1 = {
      name: 'Ticket Workflow1', description: 'Ticket Workflow', workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'date' => 21, 'month' => 4, 'year' => 2022, 'hour' => 22, 'minute' => 0 } },
        flow: { 1 => 40001 } , label: 'Ticket Updated',
        nodes: [
          action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }

    wf2 = {
      name: 'Ticket Workflow2', description: 'Ticket Workflow', workflow_type: Workflow::SCHEDULE_TYPES[:weekly],
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:weekly], 'weekdays' => [1, 2, 3], 'hour' => 22, 'minute' => 0 } },
        flow: { 1 => 40001 } , label: 'Ticket Updated',
        nodes: [
          action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }

    wf1 = create_consolidated_workflow(wf1)
    wf2 = create_consolidated_workflow(wf2)

    controller_methods = Object.new.extend(Workflow::ControllerMethods)
    allow(controller_methods).to receive(:scoper).and_return(@account.workflows.all_scheduled_workflows)

    result = controller_methods.safe_send(:bucketed_scoper)

    expect(result.present?).to eq(true)

    test_instance = Object.new.extend(FreshdeskCore::Model)
    test_instance.safe_send(:remove_workflow_schedules, @account)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:blank?).and_return(false)
    test_instance.safe_send(:remove_workflow_schedules, @account)

    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:remove_kairos_schedule).and_return(false)
    wf1.main_event.data = wf2.main_event.data
    wf1.main_event.safe_send(:add_kairos_schedule)
    wf1.main_event.data = {schedule_data: {timezone: 'Chennai', type: 10004, date: 21, month: 4, year: 2022, hour: 22, minute: 0}}
    wf1.main_event.safe_send(:add_kairos_schedule)

    test_instance = Object.new.extend(Sandbox::PostMigrationHelper)
    test_instance.safe_send(:create_workflow_schedules, @account)
    allow_any_instance_of(Workflow::WfBase).to receive(:active?).and_return(false)
    test_instance.safe_send(:create_workflow_schedules, @account)

    @account.workflows.destroy_all
  end

  it 'Itil::PlaceHoldersHelper#add_account_url_placeholder should add account url placeholder' do
    test_instance = Object.new.extend(Itil::PlaceHoldersHelper)
    ph = {helpdesk: []}
    test_instance.safe_send(:add_account_url_placeholder, ph)
    expect(ph[:helpdesk]).not_to be_empty
  end

  it 'Itil::PlaceHoldersHelper#task_placeholder should have stack_rank placeholder' do
    test_instance = Object.new.extend(Itil::PlaceHoldersHelper)
    ph = {helpdesk: []}
    test_instance.safe_send(:add_account_url_placeholder, ph)
    expect(ph[:helpdesk]).not_to be_empty
  end

  it 'Webhook triggered event parameters should be properly constructed' do
    test_instance = Object.new.extend(Va::Webhook::Util)
    expect(test_instance.safe_send(:get_matched_event_hash, nil)).to be_eql({})
    expect(test_instance.safe_send(:get_matched_event_hash, {ticket_action: :create})).to be_eql({ticket_action: :create})
  end

  it 'Scheduled workflows should set empty hash as triggered event details' do
    test_instance = Workflow::Scheduled::BaseExecutor.new
    test_event = Workflow::WorkflowEvent.new
    test_ticket = @account.tickets.order('id desc').first
    test_instance.instance_variable_set('@main_event', test_event)

    allow(test_instance).to receive(:set_thread_context).and_return(nil)
    allow(test_event).to receive(:pass_through).and_return(false)

    test_instance.safe_send(:execute_wf, test_ticket)
    expect(test_event.instance_variable_get('@triggered_event')).to be_eql({})
  end

  it 'Error messages are properly logged for the task creation failure' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload
    event_data = { performer: {"type": "3"}, events: [{ name: "approval_status", from: "--", to: "--"}] }
    se = create_event({ wf_node: 1, label: 'Priority is changed from any to any ', flow: { 1 => 40001 }, data: event_data }, wf.id)
    se.reload
    node_data = { target: 'ticket', actions: [{ name: 'planned_start_date', value: 'incorrect_date' }] }
    node = create_node({wf_node: 40001, label: "sample test#{rand(11)}", data: node_data}, se.id)
    node.reload
    test_instance = Workflow::Scheduled::BaseExecutor.new
    allow(test_instance).to receive(:log_message).and_call_original
    test_instance.instance_variable_set(:@main_event, wf.main_event)
    allow(wf.main_event).to receive(:instance_variable_set).with('@triggered_event', {})
    test_ticket = @account.tickets.order('id desc').first
    test_ticket.instance_variable_set(:@wf_action_executed, true)
    allow(test_instance).to receive(:save_evaluate_on).with(test_ticket).and_return(false)
    expect(test_instance).to receive(:log_message).with(a_string_matching(/scheduled_workflow_exec_save_failed/), anything).once
    test_instance.send(:execute_wf, test_ticket)
  ensure
    wf.delete
    se.delete
    node.delete
  end

  it 'Error messages are properly logged for the task creation failure - @errors' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload
    event_data = { performer: {"type": "3"}, events: [{ name: "approval_status", from: "--", to: "--"}] }
    se = create_event({ wf_node: 1, label: 'Priority is changed from any to any ', flow: { 1 => 40001 }, data: event_data }, wf.id)
    se.reload
    node_data = { target: 'ticket', actions: [{ name: 'planned_start_date', value: 'incorrect_date' }] }
    node = create_node({wf_node: 40001, label: "sample test#{rand(11)}", data: node_data}, se.id)
    node.reload
    test_instance = Workflow::Scheduled::BaseExecutor.new
    allow(test_instance).to receive(:log_message).and_call_original
    test_instance.instance_variable_set(:@main_event, wf.main_event)
    allow(wf.main_event).to receive(:instance_variable_set).with('@triggered_event', {})
    test_ticket = @account.tickets.order('id desc').first
    test_ticket.instance_variable_set(:@wf_action_executed, true)
    allow(test_instance).to receive(:save_evaluate_on) do |evaluate_on|
      evaluate_on&.reload
      test_instance.instance_variable_set(:@error_obj, test_ticket)
      false
    end
    expect(test_instance).to receive(:log_message).with(a_string_matching(/scheduled_workflow_exec_save_failed/), anything).once
    test_instance.send(:execute_wf, test_ticket)
  ensure
    wf.delete
    se.delete
    node.delete
  end

  it 'Should not call bulk approval create when taskable save fails' do
    wf = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ittask']})
    wf.safe_send(:update_column, :workflow_type, 10004)
    wf.safe_send(:update_column, :status, 1)
    wf.reload
    event_data = { performer: {"type": "3"}, events: [{ name: "approval_status", from: "--", to: "--"}] }
    se = create_event({ wf_node: 1, label: 'Priority is changed from any to any ', flow: { 1 => 40001 }, data: event_data }, wf.id)
    se.reload
    node_data = { target: 'ticket', actions: [{ name: 'priority', value: -1 }] }
    node = create_node({wf_node: 40001, label: "sample test#{rand(11)}", data: node_data}, se.id)
    node.reload
    test_instance = Workflow::Scheduled::BaseExecutor.new
    allow(test_instance).to receive(:log_message).and_call_original
    test_instance.instance_variable_set(:@main_event, wf.main_event)
    allow(wf.main_event).to receive(:instance_variable_set).with('@triggered_event', {})
    test_ticket = @account.tickets.order('id desc').first
    test_ticket.instance_variable_set(:@wf_action_executed, true)
    expect(test_instance).not_to receive(:invoke_bulk_approval_group_creation)
    test_instance.send(:execute_wf, test_ticket)
  ensure
    wf.delete
    se.delete
    node.delete
  end

  it 'should not assign ticket to agent who is not part of its workspace' do
    tl = ::Utils::TaggedLogger
    act_on = @account.tickets.reorder('id').first

    valid_ws_agent = act_on.workspace.agents.first
    ah = Object.new.extend(UsersHelper)
    ws_info = {
      workspace_info: [
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [],
          roles: [{ role_id: account.roles.account_admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] },
      ]
    }
    invalid_ws_agent_user = ah.add_test_esm_agent(@account, ws_info)
    rule = Workflow::WorkflowNode.new
    tests = [
      [{case: 1, skip_action: false}, {name: 'responder_id', value: valid_ws_agent.user_id.to_s}],
      [{case: 2, skip_action: true}, {name: 'responder_id', value: invalid_ws_agent_user.id.to_s}],
    ]

    allow_any_instance_of(Account).to receive(:er_wf_set_resp?).and_return(true)

    tests.each do |meta, action|
      tl.info("meta = #{meta} | action = #{action}", sout: 1)

      re = RuleEngine::Action.new(action)
      rule.instance_variable_set('@action_changes', {})
      re.instance_variable_set('@external_attr', {rule: rule})

      if meta[:skip_action]
        expect(re).not_to receive(:add_activity)
      else
        expect(re).to receive(:add_activity).exactly(1).times
      end

      re.responder_id(act_on)
    end
  end

  context '#filter_data' do
    it 'outputs empty array when event is blank' do
      data = {
        events: []
      }
      test_instance = Object.new.extend(Helpdesk::Initializers::WorkflowEvent)
      allow_any_instance_of(Helpdesk::Initializers::WorkflowEvent).to receive(:data).and_return(data)
      expect(test_instance.filter_data).to eq([])
    end

    it 'outputs value of custom_checkbox to boolean when event field_type is custom_checkbox'do
      data = {
        events: [{
          name: "ticket_action",
          value: "create"
        },
        {
          name: "ff_boolean01",
          value: "1",
          field_type: "custom_checkbox"
        }]
      }
      filter_data = [
        { event_name: "ticket_action", value: "create"},
        { event_name: "ff_boolean01", to: true}
      ]
      test_instance = Object.new.extend(Helpdesk::Initializers::WorkflowEvent)
      allow_any_instance_of(Helpdesk::Initializers::WorkflowEvent).to receive(:data).and_return(data)
      expect(test_instance.filter_data).to eq(filter_data)
    end

    it 'outputs filter_data when event field_type is nested_field'do
      data = {
        events: [{
          name: 'ffs_04', field_type: 'nested_field', from: '',
          rule_type: %w[nested_rule nested_rule],
          from_nested_rules: [
            { name: 'ffs_05', value: '' },
            { name: 'ffs_06', value: '' }
          ],
          to: 'category 1',
          to_nested_rules: [
            { name: 'ffs_05', value: 'subcategory 2' },
            { name: 'ffs_06', value: 'item 1' }
          ],
          nested_rule: [
            { name: 'ffs_05', from: '', to: 'subcategory 2' },
            { name: 'ffs_06', from: '', to: 'item 1' }
      ]}]}
      filter_data = [
        { event_name: "ffs_04", from: "", to: "category 1" },
        { event_name: "ffs_05", from: "", to: "subcategory 2" },
        { event_name: "ffs_06", from: "", to: "item 1" }
      ]
      test_instance = Object.new.extend(Helpdesk::Initializers::WorkflowEvent)
      allow_any_instance_of(Helpdesk::Initializers::WorkflowEvent).to receive(:data).and_return(data)
      expect(test_instance.filter_data).to eq(filter_data)
    end

    it 'outputs filter_data when event field_type is default_category'do
      data = {
        events: [{
          name: "category",
          field_type: "default_category",
          from: "Hardware",
          rule_type: %w[nested_rule nested_rule],
          from_nested_rules: [
            { name: "sub_category", value: "Printer" },
            { name: "item_category", value: "" }
          ],
          to: "Network",
          to_nested_rules: [
            { name: "sub_category", value: "Connectivity" },
            { name: "item_category", value: ""}
          ],
          nested_rule: [
            { name: "sub_category", from: "Printer", to: "Connectivity" },
            { name: "item_category", from: "", to: "" }
      ]}]}
      filter_data = [
        {event_name: "category", from: "Hardware", to: "Network"},
        {event_name: "sub_category", from: "Printer", to: "Connectivity"},
        {event_name: "item_category", from: "", to: ""}
      ]
      test_instance = Object.new.extend(Helpdesk::Initializers::WorkflowEvent)
      allow_any_instance_of(Helpdesk::Initializers::WorkflowEvent).to receive(:data).and_return(data)
      expect(test_instance.filter_data).to eq(filter_data)
    end
  end
end
