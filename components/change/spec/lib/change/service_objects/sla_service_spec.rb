# frozen_string_literal: true
require_relative '../../../../../sla/spec/support/sla_policy_helper'
RSpec.describe Change::ServiceObjects::SlaService do
  include Itil::ChangeHelper
  include SlaPolicyHelper
  include WorkspaceHelper
  include ActiveSupport::Testing::TimeHelpers

  context '#condition_fields_changed?' do
    it 'should return true if default fields changed' do
      change = create_change
      allow(change.sla_service).to receive(:default_fields_changed?).and_return(true)
      expect(change.sla_service.condition_fields_changed?).to be_truthy
    end

    it 'should return true if custom fields changed' do
      change = create_change
      allow(change.sla_service).to receive(:default_fields_changed?).and_return(false)
      allow(change.sla_service).to receive(:custom_fields_changed?).and_return(true)
      expect(change.sla_service.condition_fields_changed?).to be_truthy
    end

    it 'should return false if no fields changed' do
      change = create_change
      allow(change.sla_service).to receive(:default_fields_changed?).and_return(false)
      allow(change.sla_service).to receive(:custom_fields_changed?).and_return(false)
      expect(change.sla_service.condition_fields_changed?).to be_falsey
    end
  end

  context '#default_fields_changed?' do
    it 'should return true if any default fields changed' do
      change = create_change
      allow(change).to receive(:changes).and_return({ owner_id: [1, 2] })
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return false if no default fields changed' do
      change = create_change
      allow(change).to receive(:changes).and_return({})
      expect(change.sla_service.default_fields_changed?).to be_falsey
    end

    it 'should return true if owner_id is changed' do
      change = create_change
      change.owner_id = rand(2..100)
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if group_id is changed' do
      change = create_change
      change.group_id = rand(2..100)
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if impact is changed' do
      change = create_change
      change.impact = rand(2..5)
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if risk is changed' do
      change = create_change
      change.risk = rand(2..5)
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if change_type is changed' do
      change = create_change
      change.change_type = rand(2..5)
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if subject is changed' do
      change = create_change
      change.subject = Faker::Lorem.sentence
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if department_id is changed' do
      change = create_change
      change.department_id = rand(2..100)
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if category is changed' do
      change = create_change
      change.category = Faker::Lorem.sentence
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if sub_category is changed' do
      change = create_change
      change.sub_category = Faker::Lorem.sentence
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if item_category is changed' do
      change = create_change
      change.item_category = Faker::Lorem.sentence
      expect(change.sla_service.default_fields_changed?).to be_truthy
    end
  end

  context '#custom_fields_changed?' do
    it 'should return false if only date fields are changed' do
      date = create_change_date_field
      @account.clear_change_fields_from_cache
      change = create_change
      change.custom_field.send(date.column_name + '=', Time.zone.now)
      expect(change.sla_service.custom_fields_changed?).to be_falsey
    end

    it 'should return true if lookup fields are changed' do
      field = create_change_lookup_field({ data_source: 0 })
      @account.clear_change_fields_from_cache
      location_choice = Account.current.cmdb_locations.select(:id).first
      change = create_change
      change.send(field.name + '=', location_choice.id)
      expect(change.sla_service.custom_fields_changed?).to be_truthy
    end

    it 'should return false if no custom_field no additional_data present' do
      change = create_change
      allow(change).to receive(:custom_field).and_return(nil)
      allow(change).to receive(:additional_data).and_return(nil)
      expect(change.sla_service.custom_fields_changed?).to be_falsey
    end

    it 'should return true if custom_field other than date field changed' do
      field_name = Faker::Lorem.characters(number: 10)
      custom_field = @account.change_fields.create({ name: field_name, label: 'CustomText', field_type: 'custom_text', position: 0, type: 'Itil::ChangeField' })
      @account.clear_change_fields_from_cache
      ws = custom_field.workspace.make_current
      Account.current.clear_change_multi_select_fields_from_cache
      create_pcr_field_mapping(@account.id, {workspace_id: ws.display_id, type: Itil::ChangeField})
      Workspace.current.change_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: ws.display_id)
      change = create_change
      change.send(custom_field.name + '=', Faker::Lorem.sentence)
      expect(change.sla_service.custom_fields_changed?).to be_truthy
    end
  end

  context '#sla_timer_from_cache' do
    it 'should return sla_timer_from_cache' do
      change = create_change
      expect(change.sla_service.sla_timer_from_cache).to eq(@account.change_status_id_by_sla_timer_from_cache)
    end

    it 'should memoize sla_timer_from_cache' do
      change = create_change
      change.sla_service.sla_timer_from_cache
      expect(change.sla_service.instance_variable_get(:@sla_timer_from_cache)).to eq(@account.change_status_id_by_sla_timer_from_cache)
    end
  end

  context '#update_due_by?' do
    it 'should return false if base_condition is false' do
      change = create_change
      allow(change.sla_service).to receive(:base_condition).and_return(false)
      expect(change.sla_service.update_due_by?).to be_falsey
    end

    it 'should return false if manual_dueby is true' do
      change = create_change
      change.manual_dueby = true
      allow(change.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      expect(change.sla_service.update_due_by?).to be_falsey
    end

    it 'should return false if conditions_for_dueby is false' do
      change = create_change
      allow(change.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(change.sla_service).to receive(:conditions_for_dueby).and_return(false)
      expect(change.sla_service.update_due_by?).to be_falsey
    end

    it 'should return true if all conditions are true' do
      change = create_change
      allow(change.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(change.sla_service).to receive(:conditions_for_dueby).and_return(true)
      expect(change.sla_service.update_due_by?).to be_truthy
    end

  end

  context '#mod_sla_policies' do
    it 'should return change sla_policies' do
      change = create_change
      change.sla_service.mod_sla_policies.each do |policy|
        expect(policy.parent_entity).to eq('change')
      end
    end
  end

  context '#resolved_statuses' do
    it 'should return resolved statuses' do
      change = create_change
      expect(change.sla_service.resolved_statuses).to eq(Itil::ChangeConstants::RESOLVED_STATUSES)
    end
  end

  context '#default_sla_policy' do
    it 'should return default sla policy' do
      change = create_change
      expect(change.sla_service.default_sla_policy.parent_entity).to eq('change')
      expect(change.sla_service.default_sla_policy.is_default).to be_truthy
    end
  end

  context '#base_condition' do
    it 'should return true if change_sla_policy_enabled? is true' do
      change = create_change
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      expect(change.sla_service.base_condition).to be_truthy
    end

    it 'should memoize base_condition' do
      change = create_change
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      change.sla_service.base_condition
      expect(change.sla_service.instance_variable_get(:@base_condition)).to be_truthy
    end
  end

  context '#calendar_service' do
    it 'should return calendar_service' do
      change = create_change
      expect(change.sla_service.calendar_service).to be_a(Change::Services::BusinessCalendarService)
    end

    it 'should memoize calendar_service' do
      change = create_change
      change.sla_service.calendar_service
      expect(change.sla_service.instance_variable_get(:@calendar_service)).to be_a(Change::Services::BusinessCalendarService)
    end
  end

  context '#item_state' do
    it 'should return change_state' do
      change = create_change
      expect(change.sla_service.item_state).to be_a(Itil::ChangeState)
    end

    it 'should memoize item_state' do
      change = create_change
      change.sla_service.item_state
      expect(change.sla_service.instance_variable_get(:@item_state)).to be_a(Itil::ChangeState)
    end

    it 'should build and return change_state if not present' do
      change = create_change
      change.change_state = nil
      expect(change.sla_service.item_state).to be_a(Itil::ChangeState)
      expect(change.sla_service.item_state.persisted?).to be_falsey
    end
  end

  context '#initialize' do
    it 'should initialize with attr_reader item' do
      change = create_change
      expect(change.sla_service.item).to eq(change)
    end

    it 'should memoize item' do
      change = create_change
      change.sla_service.item
      expect(change.sla_service.instance_variable_get(:@item)).to eq(change)
    end
  end

  context '#fetch_sla_policies' do

    it 'should return sla_policies in order with position' do
      change = create_change
      expect(change.sla_service.fetch_sla_policies.map(&:position)).to eq(change.sla_service.fetch_sla_policies.map(&:position).sort)
    end

    it 'should return sla_policies in order with workspace_id' do
      @agent1 = add_test_agent(@account)
      @agent2 = add_test_agent(@account)
      @workspace1 = @account.workspaces.create(
        name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      @workspace2 = @account.workspaces.create(
        name: 'Workspace3', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      10.times { create_change_sla_policy(change_sla_policy_params({ workspace_id: @workspace1.display_id })) }
      10.times { create_change_sla_policy(change_sla_policy_params({ workspace_id: @workspace2.display_id })) }
      change = create_change
      expect(change.sla_service.fetch_sla_policies.map(&:workspace_id)).to eq(change.sla_service.fetch_sla_policies.map(&:workspace_id).sort.reverse)
    end
  end

  context '#set_sla_policy' do
    it 'should set sla_policy' do
      change = create_change
      sla_policy = create_change_sla_policy
      change.sla_service.set_sla_policy(sla_policy)
      expect(change.sla_policy).to eq(sla_policy)
      expect(change.sla_policy_id).to eq(sla_policy.id)
    end
  end

  context '#set_default_sla_policy' do
    it 'should set default sla_policy' do
      change = create_change
      change.sla_policy = nil
      change.sla_service.set_default_sla_policy
      expect(change.sla_policy.is_default).to be_truthy
    end
  end

  context '#sla_timer_off?' do
    it 'should return true if sla_timer_off' do
      change = create_change
      allow(change.sla_service).to receive(:sla_timer_from_cache).and_return({ on: [], off: [change.status] })
      expect(change.sla_service.sla_timer_off?(change.status)).to be_truthy
    end

    it 'should return false if sla_timer_on' do
      change = create_change
      allow(change.sla_service).to receive(:sla_timer_from_cache).and_return({ on: [change.status], off: [] })
      expect(change.sla_service.sla_timer_off?(change.status)).to be_falsey
    end
  end

  context '#resolved?' do
    it 'should return true if status in resolved_statuses' do
      change = create_change
      allow(change.sla_service).to receive(:resolved_statuses).and_return([change.status])
      expect(change.sla_service.resolved?).to be_truthy
    end

    it 'should return false if status not in resolved_statuses' do
      change = create_change
      allow(change.sla_service).to receive(:resolved_statuses).and_return([])
      expect(change.sla_service.resolved?).to be_falsey
    end
  end

  context '#sla_timer_on?' do
    it 'should return true if sla_timer_on' do
      change = create_change
      allow(change.sla_service).to receive(:sla_timer_from_cache).and_return({ on: [change.status], off: [] })
      expect(change.sla_service.sla_timer_on?(change.status)).to be_truthy
    end

    it 'should return false if sla_timer_off' do
      change = create_change
      allow(change.sla_service).to receive(:sla_timer_from_cache).and_return({ on: [], off: [change.status] })
      expect(change.sla_service.sla_timer_on?(change.status)).to be_falsey
    end
  end

  context '#compute_sla_policy?' do
    it 'should return false if base_condition is false' do
      change = create_change
      allow(change.sla_service).to receive(:base_condition).and_return(false)
      expect(change.sla_service.compute_sla_policy?).to be_falsey
    end

    it 'should return true if new_record? is true' do
      change = create_change
      allow(change.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(change).to receive(:new_record?).and_return(true)
      expect(change.sla_service.compute_sla_policy?).to be_truthy
    end

    it 'should return true if condition_fields_changed? is true' do
      change = create_change
      allow(change.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(change).to receive(:new_record?).and_return(false)
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(true)
      expect(change.sla_service.compute_sla_policy?).to be_truthy
    end

    it 'should return true if sla_policy is nil' do
      change = create_change
      allow(change.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(change).to receive(:new_record?).and_return(false)
      allow(change.sla_service).to receive(:condition_fields_changed).and_return(false)
      allow(change).to receive(:sla_policy).and_return(nil)
      expect(change.sla_service.compute_sla_policy?).to be_truthy
    end

    it 'should return true if sla_policy is deleted' do
      change = create_change
      allow(change.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(change).to receive(:new_record?).and_return(false)
      allow(change.sla_service).to receive(:condition_fields_changed).and_return(false)
      allow(change).to receive(:sla_policy).and_return(double(deleted?: true))
      expect(change.sla_service.compute_sla_policy?).to be_truthy
    end
  end

  context '#conditions_for_dueby' do
    it 'should return true if new_record? is true' do
      change = create_change
      allow(change).to receive(:new_record?).and_return(true)
      expect(change.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return true if condition_fields_changed? is true' do
      change = create_change
      allow(change).to receive(:new_record?).and_return(false)
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(true)
      expect(change.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return true if sla_policy_id_changed? is true' do
      change = create_change
      allow(change).to receive(:new_record?).and_return(false)
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(change).to receive(:sla_policy_id_changed?).and_return(true)
      expect(change.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return true if priority changed' do
      change = create_change
      allow(change).to receive(:new_record?).and_return(false)
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(change).to receive(:sla_policy_id_changed?).and_return(false)
      allow(change).to receive(:priority_changed?).and_return(true)
      expect(change.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return true if status_changed? is true and status_off_to_on? is true' do
      change = create_change
      allow(change).to receive(:new_record?).and_return(false)
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(change).to receive(:sla_policy_id_changed?).and_return(false)
      allow(change).to receive(:priority_changed?).and_return(false)
      allow(change).to receive(:status_changed?).and_return(true)
      allow(change.sla_service).to receive(:status_off_to_on?).and_return(true)
      expect(change.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return true if status_changed? is true and stopped_state_to_closed_or_resolved? is true' do
      change = create_change
      allow(change).to receive(:new_record?).and_return(false)
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(change).to receive(:sla_policy_id_changed?).and_return(false)
      allow(change).to receive(:priority_changed?).and_return(false)
      allow(change).to receive(:status_changed?).and_return(true)
      allow(change.sla_service).to receive(:status_off_to_on?).and_return(false)
      allow(change.sla_service).to receive(:stopped_state_to_closed_or_resolved?).and_return(true)
      expect(change.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return false if all conditions are false' do
      change = create_change
      allow(change).to receive(:new_record?).and_return(false)
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(change).to receive(:sla_policy_id_changed?).and_return(false)
      allow(change).to receive(:priority_changed?).and_return(false)
      allow(change).to receive(:status_changed?).and_return(false)
      allow(change.sla_service).to receive(:status_off_to_on?).and_return(false)
      allow(change.sla_service).to receive(:stopped_state_to_closed_or_resolved?).and_return(false)
      expect(change.sla_service.conditions_for_dueby).to be_falsey
    end
  end

  context '#status_off_to_on?' do
    it 'should return true if status_on? is true and item_state.sla_timer_stopped_at is not nil' do
      change = create_change
      change.change_state.sla_timer_stopped_at = Time.zone.now
      allow(change.sla_service).to receive(:sla_timer_on?).and_return(true)
      expect(change.sla_service.status_off_to_on?).to be_truthy
    end

    it 'should return false if status_on? is false' do
      change = create_change
      allow(change.sla_service).to receive(:sla_timer_on?).and_return(false)
      expect(change.sla_service.status_off_to_on?).to be_falsey
    end

    it 'should return false if item_state.sla_timer_stopped_at is nil' do
      change = create_change
      change.change_state.sla_timer_stopped_at = nil
      allow(change.sla_service).to receive(:sla_timer_on?).and_return(true)
      expect(change.sla_service.status_off_to_on?).to be_falsey
    end
  end

  context '#stopped_state_to_closed_or_resolved?' do
    it 'should return true if resolved? is true and previous_was_sla_stop_state? is true' do
      change = create_change
      allow(change.sla_service).to receive(:resolved?).and_return(true)
      allow(change.sla_service).to receive(:previous_was_sla_stop_state?).and_return(true)
      expect(change.sla_service.stopped_state_to_closed_or_resolved?).to be_truthy
    end

    it 'should return false if resolved? is false' do
      change = create_change
      allow(change.sla_service).to receive(:resolved?).and_return(false)
      allow(change.sla_service).to receive(:previous_was_sla_stop_state?).and_return(true)
      expect(change.sla_service.stopped_state_to_closed_or_resolved?).to be_falsey
    end

    it 'should return false if previous_was_sla_stop_state? is false' do
      change = create_change
      allow(change.sla_service).to receive(:resolved?).and_return(true)
      allow(change.sla_service).to receive(:previous_was_sla_stop_state?).and_return(false)
      expect(change.sla_service.stopped_state_to_closed_or_resolved?).to be_falsey
    end
  end

  context '#previous_was_sla_stop_state?' do
    it 'should return true if previous status was sla_timer_off?' do
      field = @account.change_fields.detect { |f| f.field_type == 'default_status' }
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: :off)
      status.save
      change = create_change
      change.status = status.status_id
      change.save(validate: false)
      change.reload
      change.status = 1
      expect(change.sla_service.previous_was_sla_stop_state?).to be_truthy
    end

    it 'should return false if previous status was not sla_timer_off?' do
      change = create_change
      field = @account.change_fields.detect { |f| f.field_type == 'default_status' }
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: :on)
      status.save
      change.status = status
      expect(change.sla_service.previous_was_sla_stop_state?).to be_falsey
    end
  end

  context '#update_due_by' do
    it 'should update due_by' do
      due_by = Time.zone.now + 1.day
      change = create_change
      allow(change.sla_service).to receive(:calculate_due_by).and_return(due_by)
      change.sla_service.update_due_by
      expect(change.due_by.to_fs(:db)).to eq(due_by.to_fs(:db))
    end
  end

  context '#calculate_due_by' do
    it 'should calculate due_by' do
      change = create_change
      change.group_id = @account.groups_from_cache.sample.id
      change.priority = 4
      policy = create_change_sla_policy
      change.sla_policy = policy
      expect(change.sla_service.calculate_due_by).to be_a(Time)
    end
  end

  context '#sla_detail' do
    it 'should return sla_detail' do
      change = create_change
      change.priority = 4
      policy = create_change_sla_policy
      change.sla_policy = policy
      expect(change.sla_service.sla_detail).to be_a(Helpdesk::SlaDetail)
    end
  end

  context '#business_hrs_calculation' do
    it 'should return business_hrs_calculation' do
      change = create_change
      from_time = Time.zone.now
      to_time = Time.zone.now + 1.day
      expect(change.sla_service.business_hrs_calculation(from_time, to_time, change.business_calendar)).to be_a(Numeric)
    end
  end

  context '#update_resolution_time?' do
    it 'should return false if base_condition is false' do
      change = create_change
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)
      expect(change.sla_service.update_resolution_time?).to be_falsey
    end

    it 'should return true if it is a new_record' do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change
      allow(change).to receive(:new_record?).and_return(true)
      expect(change.sla_service.update_resolution_time?).to be_truthy
    end

    it 'should return true if condition_fields_changed? is true' do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(true)
      expect(change.sla_service.update_resolution_time?).to be_truthy
    end

    it 'should return true if sla_policy_id_changed? is true' do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change
      policy = create_change_sla_policy
      change.sla_policy = policy
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(false)
      expect(change.sla_service.update_resolution_time?).to be_truthy
    end

    it 'should return true if priority_changed? is true' do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change
      change.priority = 4
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(false)
      expect(change.sla_service.update_resolution_time?).to be_truthy
    end

    it 'should return true if status_changed? is true and off_to_off_state? is false' do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change
      field = @account.change_fields.detect { |f| f.field_type == 'default_status' }
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: :off)
      status.save
      change.status = status.status_id
      change.save(validate: false)
      change.change_state.sla_timer_stopped_at = nil
      change.change_state.save(validate: false)
      change.reload
      change.change_state.reload
      change.status = @account.change_status_id_by_sla_timer_from_cache[:on].sample
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(false)
      expect(change.sla_service.update_resolution_time?).to be_truthy
    end

    it 'should return false if status_changed? and off_to_off_state? is true' do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change
      field = @account.change_fields.detect { |f| f.field_type == 'default_status' }
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: :off)
      status.save
      change.status = status.status_id
      change.save(validate: false)
      change.change_state.sla_timer_stopped_at = nil
      change.change_state.save(validate: false)
      change.reload
      change.change_state.reload
      change.sla_service.instance_variable_set(:@sla_timer_from_cache, nil)
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: :off)
      status.save
      change.status = status.status_id
      allow(change.sla_service).to receive(:condition_fields_changed?).and_return(false)
      expect(change.sla_service.update_resolution_time?).to be_falsey
    end
  end

  context '#off_to_off_state?' do
    it 'should return true if previous status was sla_timer_off? and status is not moved from off to on' do
      field = @account.change_fields.detect { |f| f.field_type == 'default_status' }
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: :off)
      status.save
      change = create_change
      change.status = status.status_id
      change.save(validate: false)
      change.reload
      allow(change.sla_service).to receive(:status_off_to_on?).and_return(false)
      change.status = 1
      expect(change.sla_service.off_to_off_state?).to be_truthy
    end

    it 'should return false if previous status was not sla_timer_off?' do
      change = create_change
      field = @account.change_fields.detect { |f| f.field_type == 'default_status' }
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: :on)
      status.save
      change.status = status
      change.save(validate: false)
      change.reload
      change.status = @account.change_status_id_by_sla_timer_from_cache[:on].sample
      expect(change.sla_service.off_to_off_state?).to be_falsey
    end

    it 'should return false if status_off_on? is true' do
      change = create_change
      allow(change.sla_service).to receive(:status_off_to_on?).and_return(true)
      expect(change.sla_service.off_to_off_state?).to be_falsey
    end
  end

  context '#update_resolution_time_by_bhrs' do
    it 'should not update resolution_time_by_bhrs if it is new record' do
      change = create_change
      allow(change).to receive(:new_record?).and_return(true)
      change.update_resolution_time_by_bhrs
      expect(change.resolution_time_by_bhrs).to be_nil
    end

    it 'should not update resolution_time_by_bhrs if sla_timer_stopped_at has value' do
      change = create_change
      change.change_state.sla_timer_stopped_at = Time.zone.now
      change.change_state.save(validate: false)
      change.reload
      change.update_resolution_time_by_bhrs
      expect(change.resolution_time_by_bhrs).to be_nil
    end

    it 'should update resolution_time_by_bhrs if sla_timer_stopped_at is nil' do
      change = create_change
      change.change_state.sla_timer_stopped_at = nil
      change.change_state.save(validate: false)
      change.reload
      reset_sla_service(change)
      change.sla_policy = create_change_sla_policy
      change.priority = 4
      change.group_id = @account.groups_from_cache.sample.id
      change.update_resolution_time_by_bhrs
      expect(change.resolution_time_by_bhrs).to be_a(Numeric)
      expect(change.change_state.resolution_time_updated_at).to be_a(Time)
    end
  end

  context '#calculate_resolution_time_by_bhrs' do
    it 'should calculate resolution_time_by_bhrs' do
      change = create_change
      change.group_id = @account.groups_from_cache.sample.id
      change.priority = 4
      policy = create_change_sla_policy
      change.resolution_time_updated_at = Time.zone.now
      change.sla_policy = policy
      change.business_calendar = @account.business_calendar.sample
      expect(change.sla_service.calculate_resolution_time_by_bhrs).to be_a(Numeric)
    end

    it 'should return round off of from and to time if override_bhrs' do
      change = create_change
      from_to = [Time.zone.now, Time.zone.now + 1.day]
      allow(change.sla_service).to receive(:get_from_and_to_time).and_return(from_to)
      allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(true)
      expect(change.sla_service.calculate_resolution_time_by_bhrs).to eq((from_to[1].to_i - from_to[0].to_i).round)
    end

    it 'should calculate calendar time if override_bhrs is false' do
      change = create_change
      change.group_id = @account.groups_from_cache.sample.id
      change.priority = 4
      policy = create_change_sla_policy
      change.sla_policy = policy
      from_to = [Time.zone.now, Time.zone.now + 1.day]
      allow(change.sla_service).to receive(:get_from_and_to_time).and_return(from_to)
      allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
      expect(change.sla_service.calculate_resolution_time_by_bhrs).to be_a(Numeric)
    end
  end

  context '#_previous_priority' do
    it 'should return previous_priority' do
      change = create_change
      change.priority = 4
      change.save
      change.reload
      change.priority = 3
      expect(change.sla_service._previous_priority).to eq(4)
    end

    it 'should return current_priority if previous_priority is nil' do
      change = create_change
      change.update_columns(priority: nil)
      change.reload
      change.priority = 4
      expect(change.sla_service._previous_priority).to eq(4)
    end

    it 'should return current_priority if it is not changed' do
      change = create_change
      change.priority = 4
      change.save
      change.reload
      change.priority = 4
      expect(change.sla_service._previous_priority).to eq(4)
    end
  end

  context '#_previous_group' do
    it 'should return previous_group' do
      change = create_change
      change.group_id = @account.groups_from_cache.sample.id
      change.save
      change.reload
      change.group_id = @account.groups_from_cache.sample.id
      expect(change.sla_service._previous_group.id).to eq(change.group_id_was)
    end

    it 'should return current_group if previous_group is nil' do
      change = create_change
      change.update_columns(group_id: nil)
      change.reload
      change.group_id = @account.groups_from_cache.sample.id
      expect(change.sla_service._previous_group).to eq(change.group)
    end

    it 'should return current_group if it is not changed' do
      change = create_change
      change.group_id = @account.groups_from_cache.sample.id
      change.save
      change.reload
      change.group_id = change.group_id
      expect(change.sla_service._previous_group).to eq(change.group)
    end
  end

  context '#_previous_business_calendar' do
    it 'should return previous_business_calendar' do
      change = create_change
      change.business_calendar = @account.business_calendar.sample
      change.save
      change.reload
      change.business_calendar = @account.business_calendar.where.not(id: change.business_calendar_id).sample
      expect(change.sla_service._previous_business_calendar.id).to eq(change.business_calendar_id_was)
    end

    it 'should return current_business_calendar if previous_business_calendar is nil' do
      change = create_change
      change.update_columns(business_calendar_id: nil)
      change.reload
      change.business_calendar = @account.business_calendar.sample
      expect(change.sla_service._previous_business_calendar).to eq(change.business_calendar)
    end

    it 'should return current_business_calendar if it is not changed' do
      change = create_change
      change.business_calendar = @account.business_calendar.sample
      change.save
      change.reload
      expect(change.sla_service._previous_business_calendar).to eq(change.business_calendar)
    end
  end

  context '#_previous_sla_policy' do
    it 'should return previous_sla_policy' do
      change = create_change
      policy = create_change_sla_policy
      change.sla_policy = policy
      change.save
      change.reload
      change.sla_policy = create_change_sla_policy
      expect(change.sla_service._previous_sla_policy).to eq(policy)
    end

    it 'should return current_sla_policy if previous_sla_policy is nil' do
      change = create_change
      change.update_columns(sla_policy_id: nil)
      change.reload
      policy = create_change_sla_policy
      change.sla_policy = policy
      expect(change.sla_service._previous_sla_policy).to eq(policy)
    end

    it 'should return current_sla_policy if it is not changed' do
      change = create_change
      policy = create_change_sla_policy
      change.sla_policy = policy
      change.save
      change.reload
      expect(change.sla_service._previous_sla_policy).to eq(policy)
    end
  end

  context '#get_from_and_to_time' do
    it 'should return resolution_time_updated_at_was and resolution_time_updated_at' do
      change = create_change
      change.change_state.resolution_time_updated_at = Time.zone.now - 1.day
      change.change_state.save(validate: false)
      change.change_state.reload
      change.reload
      reset_sla_service(change)
      change.change_state.resolution_time_updated_at = Time.zone.now
      expect(change.sla_service.get_from_and_to_time).to eq([change.change_state.resolution_time_updated_at_was, change.change_state.resolution_time_updated_at])
    end

    it 'should return created_at and resolution_time_updated_at if resolution_time_updated_at_was not present' do
      change = create_change
      change.change_state.resolution_time_updated_at = Time.zone.now
      expect(change.sla_service.get_from_and_to_time).to eq([change.created_at, change.change_state.resolution_time_updated_at])
    end

    it 'should return current time and resolution_time_updated_at if resolution_time_updated_at_was is nil and created_at is not present' do
      change = create_change
      change.created_at = nil
      resolution_time = nil
      travel_to(Time.zone.now) do
        resolution_time = Time.zone.now
        change.change_state.resolution_time_updated_at = resolution_time
        from_time, to_time = change.sla_service.get_from_and_to_time
        expect(from_time).to be_within(1.second).of(Time.zone.now)
        expect(to_time).to eq(resolution_time)
      end
    end
  end

  context '#current_account' do
    it 'should return current_account' do
      change = create_change
      expect(change.sla_service.current_account).to eq(@account)
    end

    it 'should memoize current_account' do
      change = create_change
      expect(change.sla_service.current_account).to eq(@account)
      expect(change.sla_service.instance_variable_get(:@current_account)).to eq(@account)
    end
  end
end
