# frozen_string_literal: true
require_relative '../../../../../sla/spec/support/sla_policy_helper'
RSpec.describe Problem::ServiceObjects::SlaService do
  include SlaPolicyHelper
  include Itil::ProblemHelper
  include ActiveSupport::Testing::TimeHelpers

  context '#initialize' do
    it 'should initialize with problem' do
      problem = create_problem
      expect(problem.sla_service.item).to eq(problem)
      expect(problem.sla_service.instance_variable_get(:@item)).to eq(problem)
    end

    it 'should memoize problem' do
      problem = create_problem
      expect(problem.sla_service.item).to eq(problem)
      expect(problem.sla_service.instance_variable_get(:@item)).to eq(problem)
    end
  end

  context '#conditions_fields_changed?' do
    it 'should return true if default fields changed' do
      problem = create_problem
      problem.subject = 'test'
      expect(problem.sla_service.condition_fields_changed?).to be_truthy
    end

    it 'should return true if custom fields changed' do
      problem = create_problem
      allow(problem.sla_service).to receive(:default_fields_changed?).and_return(false)
      allow(problem.sla_service).to receive(:custom_fields_changed?).and_return(true)
      expect(problem.sla_service.condition_fields_changed?).to be_truthy
    end

    it 'should return false if default and custom fields not changed' do
      problem = create_problem
      allow(problem.sla_service).to receive(:default_fields_changed?).and_return(false)
      allow(problem.sla_service).to receive(:custom_fields_changed?).and_return(false)
      expect(problem.sla_service.condition_fields_changed?).to be_falsey
    end
  end

  context '#default_fields_changed?' do
    it 'should return true if default fields changed' do
      problem = create_problem
      allow(problem).to receive(:changes).and_return({ owner_id: [1, 2] })
      expect(problem.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return false if default fields not changed' do
      problem = create_problem
      allow(change).to receive(:changes).and_return({})
      expect(problem.sla_service.default_fields_changed?).to be_falsey
    end

    it 'should return true if owner_id is changed' do
      problem = create_problem
      problem.owner_id = rand(10000)
      expect(problem.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if group_id is changed' do
      problem = create_problem
      problem.group_id = rand(10000)
      expect(problem.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if impact is changed' do
      problem = create_problem
      problem.impact = rand(2..4)
      expect(problem.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if subject is changed' do
      problem = create_problem
      problem.subject = Faker::Lorem.sentence
      expect(problem.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if department_id is changed' do
      problem = create_problem
      problem.department_id = rand(10000)
      expect(problem.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if category is changed' do
      problem = create_problem
      problem.category = Faker::Lorem.characters(number: 10)
      expect(problem.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if sub_category is changed' do
      problem = create_problem
      problem.sub_category = Faker::Lorem.characters(number: 10)
      expect(problem.sla_service.default_fields_changed?).to be_truthy
    end

    it 'should return true if item_category is changed' do
      problem = create_problem
      problem.item_category = Faker::Lorem.characters(number: 10)
      expect(problem.sla_service.default_fields_changed?).to be_truthy
    end
  end

  context '#custom_fields_changed?' do
    it 'should return false if only date fields are changed' do
      date_field = create_problem_date_field
      problem = create_problem
      problem.custom_field.send("#{date_field.column_name}=", Time.zone.now)
      expect(problem.sla_service.custom_fields_changed?).to be_falsey
    end

    it 'should return false if date_fields in additional_data are changed' do
      problem = create_problem
      problem.additional_data.send("#{Itil::ProblemField::GLOBAL_FIELD_COLUMNS[:custom_date].sample}=", Time.zone.now)
      expect(problem.sla_service.custom_fields_changed?).to be_falsey
    end

    it 'should return false if no custom_field and no additional_field present' do
      problem = create_problem
      allow(problem).to receive(:custom_field).and_return(nil)
      allow(problem).to receive(:additional_data).and_return(nil)
      expect(problem.sla_service.custom_fields_changed?).to be_falsey
    end

    it 'should return true if custom_field is present and any field other than date fields are changed' do
      problem = create_problem
      problem.custom_field.send("#{Itil::ProblemField::CHARACTER_FIELDS.sample}=", Faker::Lorem.sentence)
      expect(problem.sla_service.custom_fields_changed?).to be_truthy
    end

    it 'should return true if additional_data is present and any field other than date fields are changed' do
      problem = create_problem
      problem.additional_data.send("#{Itil::ProblemField::GLOBAL_FIELD_COLUMNS[:custom_text].sample}=", Faker::Lorem.sentence)
      expect(problem.sla_service.custom_fields_changed?).to be_truthy
    end
  end

  context '#sla_timer_cache' do
    it 'should return sla_timer_from_cache' do
      problem = create_problem
      expect(problem.sla_service.sla_timer_from_cache).to eq(@account.problem_status_id_by_sla_timer_from_cache)
    end

    it 'should memoize sla_timer_from_cache' do
      problem = create_problem
      expect(problem.sla_service.sla_timer_from_cache).to eq(@account.problem_status_id_by_sla_timer_from_cache)
      expect(problem.sla_service.instance_variable_get(:@_sla_timer_from_cache)).to eq(@account.problem_status_id_by_sla_timer_from_cache)
    end
  end

  context '#update_due_by?' do
    it 'should return false if base_condition is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(false)
      expect(problem.sla_service.update_due_by?).to be_falsey
    end

    it 'should return false if manual_dueby is true' do
      problem = create_problem
      problem.manual_dueby = true
      expect(problem.sla_service.update_due_by?).to be_falsey
    end

    it 'should return false if conditions_for_dueby is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_enabled_for_self?).and_return(false)
      allow(problem.sla_service).to receive(:conditions_for_dueby).and_return(false)
      expect(problem.sla_service.update_due_by?).to be_falsey
    end

    it 'should return true if base_condition is true and manual_dueby is false and conditions_for_dueby is true' do
      allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem.sla_service).to receive(:conditions_for_dueby).and_return(true)
      expect(problem.sla_service.update_due_by?).to be_truthy
    end
  end

  context '#mod_sla_policies' do
    it 'should return change sla_policies' do
      problem = create_problem
      problem.sla_service.mod_sla_policies.each do |sla_policy|
        expect(sla_policy.parent_entity).to eq('problem')
      end
    end
  end

  context '#resolved_statuses' do
    it 'should return resolved_statuses' do
      problem = create_problem
      expect(problem.sla_service.resolved_statuses).to eq(Itil::ProblemConstants::RESOLVED_STATUSES)
    end
  end

  context '#default_sla_policy' do
    it 'should return problem_default sla_policy' do
      problem = create_problem
      expect(problem.sla_service.default_sla_policy).to eq(problem.workspace.sla_policies.problem_default)
      expect(problem.sla_service.instance_variable_get(:@_default_sla_policy)).to eq(problem.workspace.sla_policies.problem_default)
      expect(problem.sla_service.default_sla_policy.parent_entity).to eq('problem')
      expect(problem.sla_service.default_sla_policy.is_default).to be_truthy
    end
  end

  context '#base_condition' do
    it 'should return problem_sla_policy_enabled?' do
      problem = create_problem
      expect(problem.sla_service.base_condition).to eq(@account.problem_sla_policy_enabled?)
      expect(problem.sla_service.instance_variable_get(:@_base_condition)).to eq(@account.problem_sla_policy_enabled?)
    end

    it 'should return true if problem_sla_policy_enabled? is true' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      expect(problem.sla_service.base_condition).to be_truthy
    end

    it 'should return false if problem_sla_policy_enabled? is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(false)
      expect(problem.sla_service.base_condition).to be_falsey
    end
  end

  context '#calendar_service' do
    it 'should return BusinessCalendarService' do
      problem = create_problem
      expect(problem.sla_service.calendar_service).to be_instance_of(Problem::Services::BusinessCalendarService)
      expect(problem.sla_service.instance_variable_get(:@_calendar_service)).to be_instance_of(Problem::Services::BusinessCalendarService)
    end

    it 'should memoize BusinessCalendarService' do
      problem = create_problem
      expect(problem.sla_service.calendar_service).to be_instance_of(Problem::Services::BusinessCalendarService)
      expect(problem.sla_service.instance_variable_get(:@_calendar_service)).to be_instance_of(Problem::Services::BusinessCalendarService)
    end
  end

  context '#item_state' do
    it 'should return problem_state' do
      problem = create_problem
      expect(problem.sla_service.item_state).to eq(problem.problem_state)
      expect(problem.sla_service.instance_variable_get(:@_item_state)).to eq(problem.problem_state)
    end

    it 'should memoize problem_state' do
      problem = create_problem
      expect(problem.sla_service.item_state).to eq(problem.problem_state)
      expect(problem.sla_service.instance_variable_get(:@_item_state)).to eq(problem.problem_state)
    end

    it 'should build problem_state if not present' do
      problem = create_problem
      problem.problem_state.destroy
      expect(problem.sla_service.item_state).to be_an_instance_of(Itil::ProblemState)
    end
  end

  context '#fetch_sla_policies' do
    before do
      @agent1 = add_test_agent(@account)
      @agent2 = add_test_agent(@account)
    end
    it 'should return sla_policies' do
      problem = create_problem
      10.times { create_problem_sla_policy }
      expect(problem.sla_service.fetch_sla_policies.first).to be_a(Helpdesk::SlaPolicy)
      expect(problem.sla_service.fetch_sla_policies.first.parent_entity).to eq('problem')
    end

    it 'should return sla_policies in order with position' do
      problem = create_problem
      10.times { create_problem_sla_policy }
      expect(problem.sla_service.fetch_sla_policies.map(&:position)).to eq(problem.sla_service.fetch_sla_policies.map(&:position).sort)
    end

    it 'should return sla_policies in order with workspace_id' do

      @workspace1 = @account.workspaces.create(
        name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      @workspace2 = @account.workspaces.create(
        name: 'Workspace3', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )
      10.times { create_problem_sla_policy(problem_sla_policy_params({ workspace_id: @workspace1.display_id })) }
      10.times { create_problem_sla_policy(problem_sla_policy_params({ workspace_id: @workspace2.display_id })) }
      problem = create_problem
      expect(problem.sla_service.fetch_sla_policies.map(&:workspace_id)).to eq(problem.sla_service.fetch_sla_policies.map(&:workspace_id).sort.reverse)
    end
  end

  context '#set_sla_policy' do
    it 'should set sla_policy' do
      problem = create_problem
      sla_policy = create_problem_sla_policy
      problem.sla_service.set_sla_policy(sla_policy)
      expect(problem.sla_policy).to eq(sla_policy)
      expect(problem.sla_policy_id).to eq(sla_policy.id)
    end
  end

  context '#set_default_sla_policy' do
    it 'should set default_sla_policy' do
      problem = create_problem
      problem.sla_policy = nil
      problem.sla_service.set_default_sla_policy
      expect(problem.sla_policy).to eq(problem.workspace.sla_policies.problem_default)
    end
  end

  context '#sla_timer_off?' do
    it 'should return true if status in sla_timer_from_cache[:off]' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_timer_from_cache).and_return({ off: [1, 2, 3] })
      expect(problem.sla_service.sla_timer_off?(1)).to be_truthy
    end

    it 'should return false if status not in sla_timer_from_cache[:off]' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_timer_from_cache).and_return({ off: [1, 2, 3] })
      expect(problem.sla_service.sla_timer_off?(4)).to be_falsey
    end
  end

  context '#sla_timer_on?' do
    it 'should return true if status in sla_timer_from_cache[:on]' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_timer_from_cache).and_return({ on: [1, 2, 3] })
      expect(problem.sla_service.sla_timer_on?(1)).to be_truthy
    end

    it 'should return false if status not in sla_timer_from_cache[:on]' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_timer_from_cache).and_return({ on: [1, 2, 3] })
      expect(problem.sla_service.sla_timer_on?(4)).to be_falsey
    end
  end

  context '#resolved?' do
    it 'should return true if status in resolved_statuses' do
      problem = create_problem
      allow(problem.sla_service).to receive(:resolved_statuses).and_return([problem.status])
      expect(problem.sla_service.resolved?).to be_truthy
    end

    it 'should return false if status not in resolved_statuses' do
      problem = create_problem
      allow(problem.sla_service).to receive(:resolved_statuses).and_return([problem.status * 2])
      expect(problem.sla_service.resolved?).to be_falsey
    end
  end

  context '#compute_sla_policy?' do
    it 'should return true if sla_enabled_for_self? is true and item is new_record?' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(problem).to receive(:new_record?).and_return(true)
      expect(problem.sla_service.compute_sla_policy?).to be_truthy
    end

    it 'should return true if sla_enabled_for_self? is true and condition_fields_changed? is true' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(true)
      expect(problem.sla_service.compute_sla_policy?).to be_truthy
    end

    it 'should return true if sla_enabled_for_self? is true and item.sla_policy is nil' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(problem).to receive(:new_record?).and_return(false)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy).and_return(nil)
      expect(problem.sla_service.compute_sla_policy?).to be_truthy
    end

    it 'should return true if sla_enabled_for_self? is true and item.sla_policy is deleted' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(problem).to receive(:sla_policy).and_return(double(deleted?: true))
      expect(problem.sla_service.compute_sla_policy?).to be_truthy
    end

    it 'should return false if sla_enabled_for_self? is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_enabled_for_self?).and_return(false)
      expect(problem.sla_service.compute_sla_policy?).to be_falsey
    end

    it 'should return false if sla_enabled_for_self? is true and item is not new_record? and condition_fields_changed? is false and item.sla_policy is not nil and item.sla_policy is not deleted' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
      allow(problem).to receive(:new_record?).and_return(false)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy).and_return(create_problem_sla_policy)
      expect(problem.sla_service.compute_sla_policy?).to be_falsey
    end
  end

  context '#conditions_for_dueby' do
    it 'should return true if item is new_record?' do
      problem = create_problem
      allow(problem).to receive(:new_record?).and_return(true)
      expect(problem.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return true if condition_fields_changed? is true' do
      problem = create_problem
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(true)
      expect(problem.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return true if item.sla_policy_id_changed? is true' do
      problem = create_problem
      allow(problem).to receive(:new_record?).and_return(false)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy_id_changed?).and_return(true)
      expect(problem.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return true if item.priority_changed? is true' do
      problem = create_problem
      allow(problem).to receive(:new_record?).and_return(false)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy_id_changed?).and_return(false)
      allow(problem).to receive(:priority_changed?).and_return(true)
      expect(problem.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return true if item.status_changed? is true and status_off_to_on? is true' do
      problem = create_problem
      allow(problem).to receive(:new_record?).and_return(false)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy_id_changed?).and_return(false)
      allow(problem).to receive(:priority_changed?).and_return(false)
      allow(problem).to receive(:status_changed?).and_return(true)
      allow(problem.sla_service).to receive(:status_off_to_on?).and_return(true)
      expect(problem.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return true if item.status_changed? is true and stopped_state_to_closed_or_resolved? is true' do
      problem = create_problem
      allow(problem).to receive(:new_record?).and_return(false)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy_id_changed?).and_return(false)
      allow(problem).to receive(:priority_changed?).and_return(false)
      allow(problem).to receive(:status_changed?).and_return(true)
      allow(problem.sla_service).to receive(:status_off_to_on?).and_return(false)
      allow(problem.sla_service).to receive(:stopped_state_to_closed_or_resolved?).and_return(true)
      expect(problem.sla_service.conditions_for_dueby).to be_truthy
    end

    it 'should return false if item is not new_record? and condition_fields_changed? is false and item.sla_policy_id_changed? is false and item.priority_changed? is false and item.status_changed? is false' do
      problem = create_problem
      allow(problem).to receive(:new_record?).and_return(false)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy_id_changed?).and_return(false)
      allow(problem).to receive(:priority_changed?).and_return(false)
      allow(problem).to receive(:status_changed?).and_return(false)
      expect(problem.sla_service.conditions_for_dueby).to be_falsey
    end
  end

  context '#status_off_to_on?' do
    it 'should return true if status_on? is true and item_state.sla_timer_stopped_at is not nil' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_timer_on?).and_return(true)
      allow(problem.sla_service).to receive(:item_state).and_return(double(sla_timer_stopped_at: Time.zone.now))
      expect(problem.sla_service.status_off_to_on?).to be_truthy
    end

    it 'should return false if status_on? is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_timer_on?).and_return(false)
      expect(problem.sla_service.status_off_to_on?).to be_falsey
    end

    it 'should return false if item_state.sla_timer_stopped_at is nil' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_timer_on?).and_return(true)
      allow(problem.sla_service).to receive(:item_state).and_return(double(sla_timer_stopped_at: nil))
      expect(problem.sla_service.status_off_to_on?).to be_falsey
    end
  end

  context '#stopped_state_to_closed_or_resolved?' do

    it 'should return true if resolved? is true and previous_was_sla_stop_state? is true' do
      problem = create_problem
      allow(problem.sla_service).to receive(:resolved?).and_return(true)
      allow(problem.sla_service).to receive(:previous_was_sla_stop_state?).and_return(true)
      expect(problem.sla_service.stopped_state_to_closed_or_resolved?).to be_truthy
    end

    it 'should return false if resolved? is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:resolved?).and_return(false)
      expect(problem.sla_service.stopped_state_to_closed_or_resolved?).to be_falsey
    end

    it 'should return false if previous_was_sla_stop_state? is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:resolved?).and_return(true)
      allow(problem.sla_service).to receive(:previous_was_sla_stop_state?).and_return(false)
      expect(problem.sla_service.stopped_state_to_closed_or_resolved?).to be_falsey
    end
  end

  context '#previous_was_sla_stop_state?' do
    it 'should return true if sla_timer_off? is true' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_timer_off?).and_return(true)
      expect(problem.sla_service.previous_was_sla_stop_state?).to be_truthy
    end

    it 'should return false if sla_timer_off? is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:sla_timer_off?).and_return(false)
      expect(problem.sla_service.previous_was_sla_stop_state?).to be_falsey
    end

    it 'should return true if previous status was sla_timer_off?' do
      field = @account.problem_fields.detect { |f| f.field_type == 'default_status' }
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: :off)
      status.save
      problem = create_problem
      problem.status = status.status_id
      problem.save(validate: false)
      problem.reload
      problem.status = 1
      expect(problem.sla_service.previous_was_sla_stop_state?).to be_truthy
    end

    it 'should return false if previous status was not sla_timer_off?' do
      problem = create_problem
      field = @account.problem_fields.detect { |f| f.field_type == 'default_status' }
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: :on)
      status.save
      problem.status = status
      expect(problem.sla_service.previous_was_sla_stop_state?).to be_falsey
    end

  end

  context '#sla_enabled_for_self?' do
    it 'should return true if base_condition is true and item is new_record?' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem).to receive(:new_record?).and_return(true)
      expect(problem.sla_service.sla_enabled_for_self?).to be_truthy
    end

    it 'should return true if base_condition is true and item is not new_record? and item.manual_dueby is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem).to receive(:new_record?).and_return(false)
      allow(problem).to receive(:manual_dueby).and_return(false)
      expect(problem.sla_service.sla_enabled_for_self?).to be_truthy
    end

    it 'should return false if base_condition is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(false)
      expect(problem.sla_service.sla_enabled_for_self?).to be_falsey
    end

    it 'should return false if base_condition is true and item is not new_record? and item.manual_dueby is true' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem).to receive(:new_record?).and_return(false)
      allow(problem).to receive(:manual_dueby).and_return(true)
      expect(problem.sla_service.sla_enabled_for_self?).to be_falsey
    end
  end

  context '#update_due_by' do
    it 'should update due_by' do
      problem = create_problem
      due_by = Time.zone.now + 1.day
      allow(problem.sla_service).to receive(:calculate_due_by).and_return(due_by)
      problem.sla_service.update_due_by
      expect(problem.due_by.to_fs(:db)).to eq(due_by.to_fs(:db))
    end
  end

  context '#calculate_due_by' do
    it 'should calculate due_by' do
      problem = create_problem
      problem.group_id = @account.groups_from_cache.sample.id
      problem.priority = rand(2..4)
      problem.sla_policy = create_problem_sla_policy
      expect(problem.sla_service.calculate_due_by).to be_a(Time)
    end
  end

  context '#sla_detail' do
    it 'should return sla_detail' do
      problem = create_problem
      problem.sla_policy = create_problem_sla_policy
      expect(problem.sla_service.sla_detail).to be_a(Helpdesk::SlaDetail)
    end
  end

  context '#business_hrs_calculation' do
    it 'should return business_hrs_calculation' do
      problem = create_problem
      expect(problem.sla_service.business_hrs_calculation(Time.zone.now, Time.zone.now + 1.day, problem.business_calendar)).to be_a(Numeric)
    end
  end

  context '#update_resolution_time?' do
    it 'should return true if base_condition is true and item is new_record? and item.manual_dueby is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem).to receive(:new_record?).and_return(true)
      allow(problem).to receive(:manual_dueby).and_return(false)
      expect(problem.sla_service.update_resolution_time?).to be_truthy
    end

    it 'should return false if base_condition is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(false)
      expect(problem.sla_service.update_resolution_time?).to be_falsey
    end

    it 'should return false if base_condition is true and item is not new_record? and item.manual_dueby is true' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem).to receive(:new_record?).and_return(false)
      allow(problem).to receive(:manual_dueby).and_return(true)
      expect(problem.sla_service.update_resolution_time?).to be_falsey
    end

    it 'should return true if condition_fields_changed? is true' do
      allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(true)
      expect(problem.sla_service.update_resolution_time?).to be_truthy
    end

    it 'should return true if item.sla_policy_id_changed? is true' do
      allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy_id_changed?).and_return(true)
      expect(problem.sla_service.update_resolution_time?).to be_truthy
    end

    it 'should return true if item.priority_changed? is true' do
      allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy_id_changed?).and_return(false)
      allow(problem).to receive(:priority_changed?).and_return(true)
      expect(problem.sla_service.update_resolution_time?).to be_truthy
    end

    it 'should return true if item.status_changed? is true and off_to_off_state? is false' do
      allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy_id_changed?).and_return(false)
      allow(problem).to receive(:priority_changed?).and_return(false)
      allow(problem).to receive(:status_changed?).and_return(true)
      allow(problem.sla_service).to receive(:off_to_off_state?).and_return(false)
      expect(problem.sla_service.update_resolution_time?).to be_truthy
    end

    it 'should return false if item.status_changed? is true and off_to_off_state? is true' do
      problem = create_problem
      allow(problem.sla_service).to receive(:base_condition).and_return(true)
      allow(problem.sla_service).to receive(:condition_fields_changed?).and_return(false)
      allow(problem).to receive(:sla_policy_id_changed?).and_return(false)
      allow(problem).to receive(:priority_changed?).and_return(false)
      allow(problem).to receive(:status_changed?).and_return(true)
      allow(problem.sla_service).to receive(:off_to_off_state?).and_return(true)
      expect(problem.sla_service.update_resolution_time?).to be_falsey
    end
  end

  context '#off_to_off_state?' do
    it 'should return true if status_off_to_on? is false and previous_was_sla_stop_state is true' do
      problem = create_problem
      allow(problem.sla_service).to receive(:status_off_to_on?).and_return(false)
      allow(problem.sla_service).to receive(:previous_was_sla_stop_state?).and_return(true)
      expect(problem.sla_service.off_to_off_state?).to be_truthy
    end

    it 'should return false if status_off_to_on? is true' do
      problem = create_problem
      allow(problem.sla_service).to receive(:status_off_to_on?).and_return(true)
      expect(problem.sla_service.off_to_off_state?).to be_falsey
    end

    it 'should return false if previous_was_sla_stop_state is false' do
      problem = create_problem
      allow(problem.sla_service).to receive(:status_off_to_on?).and_return(false)
      allow(problem.sla_service).to receive(:previous_was_sla_stop_state?).and_return(false)
      expect(problem.sla_service.off_to_off_state?).to be_falsey
    end
  end

  context '#update_resolution_time_by_bhrs' do
    it 'should not update resolution_time_by_bhrs if it is new record' do
      problem = create_problem
      allow(problem).to receive(:new_record?).and_return(true)
      problem.sla_service.update_resolution_time_by_bhrs
      expect(problem.resolution_time_by_bhrs).to be_nil
    end

    it 'should not update resolution_time_by_bhrs if sla_timer_stopped_at has value' do
      problem = create_problem
      allow(problem).to receive(:new_record?).and_return(false)
      problem.problem_state.sla_timer_stopped_at = Time.zone.now
      problem.sla_service.update_resolution_time_by_bhrs
      expect(problem.resolution_time_by_bhrs).to be_nil
    end

    it 'should update resolution_time_by_bhrs if sla_timer_stopped_at is nil' do
      problem = create_problem
      problem.priority = 4
      problem.group_id = @account.groups_from_cache.sample.id
      allow(problem).to receive(:new_record?).and_return(false)
      problem.problem_state.sla_timer_stopped_at = nil
      problem.sla_service.update_resolution_time_by_bhrs
      expect(problem.resolution_time_by_bhrs).to be_a(Numeric)
      expect(problem.problem_state.resolution_time_updated_at).to be_a(Time)
    end
  end

  context '#calculate_resolution_time_by_bhrs' do
    it 'should calculate resolution_time_by_bhrs' do
      problem = create_problem
      problem.priority = 4
      problem.group_id = @account.groups_from_cache.sample.id
      problem.sla_policy = create_problem_sla_policy
      problem.business_calendar = @account.business_calendar.sample
      problem.problem_state.resolution_time_updated_at = Time.zone.now - 1.day
      expect(problem.sla_service.calculate_resolution_time_by_bhrs).to be_a(Numeric)
    end

    it 'should return round off of from and to time if override_bhrs' do
      problem = create_problem
      from_to = [Time.zone.now, Time.zone.now + 1.day]
      allow(problem.sla_service).to receive(:get_from_and_to_time).and_return(from_to)
      allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(true)
      problem.sla_policy = create_problem_sla_policy
      problem.business_calendar = @account.business_calendar.sample
      expect(problem.sla_service.calculate_resolution_time_by_bhrs).to eq((from_to[1] - from_to[0]).round)
    end

    it 'should calculate calendar time if not override_bhrs' do
      problem = create_problem
      problem.priority = 4
      problem.group_id = @account.groups_from_cache.sample.id
      problem.sla_policy = create_problem_sla_policy
      problem.business_calendar = @account.business_calendar.sample
      from_to = [Time.zone.now, Time.zone.now + 1.day]
      allow(problem.sla_service).to receive(:get_from_and_to_time).and_return(from_to)
      allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
      expect(problem.sla_service.calculate_resolution_time_by_bhrs).to be_a(Numeric)
    end
  end

  context '#_previous_priority' do
    it 'should return previous_priority' do
      problem = create_problem
      problem.priority = 4
      problem.save(validate: false)
      problem.reload
      problem.priority = 3
      expect(problem.sla_service._previous_priority).to eq(4)
    end

    it 'should return current priority if previous_priority is not present' do
      problem = create_problem
      problem.update_columns(priority: nil)
      problem.reload
      problem.priority = 3
      expect(problem.sla_service._previous_priority).to eq(3)
    end

    it 'should return current priority if priority is not changed' do
      problem = create_problem
      problem.priority = 4
      problem.save(validate: false)
      problem.reload
      problem.priority = 4
      expect(problem.sla_service._previous_priority).to eq(4)
    end
  end

  context '#_previous_group_id' do
    it 'should return previous_group_id' do
      problem = create_problem
      problem.group_id = @account.groups_from_cache.sample.id
      problem.save(validate: false)
      problem.reload
      problem.group_id = @account.groups_from_cache.sample.id
      expect(problem.sla_service._previous_group.id).to eq(problem.group_id_was)
    end

    it 'should return current group_id if previous_group_id is not present' do
      problem = create_problem
      problem.group_id = nil
      problem.save(validate: false)
      problem.reload
      problem.group_id = @account.groups_from_cache.sample.id
      expect(problem.sla_service._previous_group.id).to eq(problem.group_id)
    end

    it 'should return current group_id if group_id is not changed' do
      problem = create_problem
      problem.group_id = @account.groups_from_cache.sample.id
      problem.save(validate: false)
      problem.reload
      problem.group_id = problem.group_id
      expect(problem.sla_service._previous_group.id).to eq(problem.group_id)
    end
  end

  context '#_previous_sla_policy_id' do
    it 'should return previous_sla_policy_id' do
      problem = create_problem
      problem.sla_policy = create_problem_sla_policy
      problem.save(validate: false)
      problem.reload
      problem.sla_policy = create_problem_sla_policy
      expect(problem.sla_service._previous_sla_policy.id).to eq(problem.sla_policy_id_was)
    end

    it 'should return current sla_policy_id if previous_sla_policy_id is not present' do
      problem = create_problem
      problem.update_columns(sla_policy_id: nil)
      problem.reload
      problem.sla_policy = create_problem_sla_policy
      expect(problem.sla_service._previous_sla_policy.id).to eq(problem.sla_policy_id)
    end

    it 'should return current sla_policy_id if sla_policy_id is not changed' do
      problem = create_problem
      problem.sla_policy = create_problem_sla_policy
      problem.save(validate: false)
      problem.reload
      problem.sla_policy = problem.sla_policy
      expect(problem.sla_service._previous_sla_policy.id).to eq(problem.sla_policy_id)
    end
  end

  context '#_previous_business_calendar' do
    it 'should return previous_business_calendar' do
      problem = create_problem
      problem.business_calendar = @account.business_calendar.sample
      problem.save(validate: false)
      problem.reload
      problem.business_calendar = @account.business_calendar.sample
      expect(problem.sla_service._previous_business_calendar.id).to eq(problem.business_calendar_id_was)
    end

    it 'should return current business_calendar if previous_business_calendar is not present' do
      problem = create_problem
      problem.business_calendar = nil
      problem.save(validate: false)
      problem.reload
      problem.business_calendar = @account.business_calendar.sample
      expect(problem.sla_service._previous_business_calendar.id).to eq(problem.business_calendar_id)
    end

    it 'should return current business_calendar if business_calendar_id is not changed' do
      problem = create_problem
      problem.business_calendar = @account.business_calendar.sample
      problem.save(validate: false)
      problem.reload
      problem.business_calendar = problem.business_calendar
      expect(problem.sla_service._previous_business_calendar.id).to eq(problem.business_calendar_id)
    end
  end

  context '#get_from_and_to_time' do
    it 'should return resolution_time_updated_at_was and resolution_time_updated_at' do
      problem = create_problem
      problem.problem_state.resolution_time_updated_at = Time.zone.now - 1.day
      problem.save
      problem.problem_state.save
      problem.reload
      problem.remove_instance_variable(:@sla_service) if problem.instance_variable_defined?(:@sla_service)
      problem.problem_state.resolution_time_updated_at = Time.zone.now
      expect(problem.sla_service.get_from_and_to_time).to eq([problem.problem_state.resolution_time_updated_at_was, problem.problem_state.resolution_time_updated_at])
    end

    it 'should return created_at and resolution_time_updated_at if resolution_time_updated_at_was not present' do
      problem = create_problem
      problem.problem_state.resolution_time_updated_at = nil
      problem.problem_state.save
      problem.reload
      problem.remove_instance_variable(:@sla_service) if problem.instance_variable_defined?(:@sla_service)
      problem.problem_state.resolution_time_updated_at = Time.zone.now + 1.day
      expect(problem.sla_service.get_from_and_to_time).to eq([problem.created_at, problem.resolution_time_updated_at])
    end

    it 'should return current time and resolution_time_updated_at if resolution_time_updated_at_was is nil and created_at is not present' do
      problem = create_problem
      problem.created_at = nil
      resolution_time = nil
      travel_to(Time.zone.now) do
        resolution_time = Time.zone.now + 1.day
        problem.problem_state.resolution_time_updated_at = resolution_time
        from_time, to_time = problem.sla_service.get_from_and_to_time
        expect(from_time).to be_within(1.second).of(Time.zone.now)
        expect(to_time).to eq(resolution_time)
      end
    end
  end

  context '#current_account' do
    it 'should return current_account' do
      problem = create_problem
      expect(problem.sla_service.current_account).to eq(@account)
    end

    it 'should memoize current_account' do
      problem = create_problem
      expect(problem.sla_service.current_account).to eq(@account)
      expect(problem.sla_service.instance_variable_get(:@current_account)).to eq(@account)
    end
  end
end
