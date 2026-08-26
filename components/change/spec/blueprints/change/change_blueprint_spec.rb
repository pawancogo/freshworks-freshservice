# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Change::ChangeBlueprint do
  include(Itil::ChangeHelper)
  include(ItilFieldsHelper)
  include(GroupsTestHelper)
  include WorkspaceHelper
  include Itil::ApprovalHelper

  before_all do
    @account.make_current
  end

  describe 'JSON render' do

    it 'should return empty array if multi select dropdown choices are nil' do
      c_field = create_custom_field('change', { field_type: 'custom_multi_select_dropdown' })
      change = create_change(change_params)
      # custom_field_hash_v2 reads workspace.change_fields_from_cache, not Account#change_fields_from_cache
      allow(change.workspace).to receive(:change_fields_from_cache).and_return([c_field])
      allow_any_instance_of(Itil::ChangeCustField).to receive(:customfield_values).and_return({})
      allow_any_instance_of(Itil::MultiselectMethods).to receive(:multi_select_data).and_return({ })
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      field_json = json[:custom_fields]&.find { |f| f[:name] == c_field.name }
      expect(field_json).to be_present
      expect(field_json[:value].size).to eq(0)
    end

    it 'should return proper array if multi select dropdown choices are not nil' do
      c_field = create_custom_field('change', { field_type: 'custom_multi_select_dropdown' })
      change = create_change(change_params)
      allow(change.workspace).to receive(:change_fields_from_cache).and_return([c_field])
      allow_any_instance_of(Itil::ChangeCustField).to receive(:customfield_values).and_return({})
      multi_select_field_hash = {}
      multi_select_field_hash[c_field.name] = [1, 2, 3, 4]
      allow_any_instance_of(Itil::MultiselectMethods).to receive(:multi_select_data).and_return(multi_select_field_hash)
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      field_json = json[:custom_fields]&.find { |f| f[:name] == c_field.name }
      expect(field_json).to be_present
      expect(field_json[:value].size).to eq(4)
    end

    it 'should render custom planning fields values when present' do
      custom_planning_fields = []
      custom_planning_fields << @account.change_planning_fields.create(name: Faker::Lorem.characters(number: 10), label: Faker::Lorem.characters(number: 10), field_type: 'planning_field', field_options: { 'meta' => {} }, description: Faker::Lorem.word, active: true, position: 1, workspace_id: Workspace.primary_workspace.display_id)
      custom_planning_fields << @account.change_planning_fields.create(name: Faker::Lorem.characters(number: 10), label: Faker::Lorem.characters(number: 10), field_type: 'planning_field', field_options: { 'meta' => {} }, description: Faker::Lorem.word, active: true, position: 1, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      @account.clear_change_planning_fields_from_cache
      Workspace.primary_workspace.clear_change_planning_fields_from_cache
      @account.reload
      change = create_change(change_params.merge(workspace_id: Workspace.primary_workspace_display_id))
      custom_planning_fields.each do |cpf|
        change.change_analysis_plans.create(field_id: cpf.id, description: Faker::Lorem.characters(number: 10), user_id: User.first.id)
      end
      allow_any_instance_of(Workspace).to receive(:change_fields_from_cache).and_return(@account.change_fields_from_cache)
      allow_any_instance_of(Workspace).to receive(:change_planning_fields_from_cache).and_return(@account.change_planning_fields_from_cache)
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:custom_planning_fields]).not_to be_empty
      expect(json[:custom_planning_fields].count).to eq(custom_planning_fields.count)
    end

    context '#initiating_change_preview' do
      before do
        User.first.make_current
        allow(Account.current).to receive(:workload_management_enabled?).and_return(true)
      end

      let(:expected_keys) do
        %w(id agent_id display_id human_display_id requester_id risk approval_status change_window_id
          group_id department_id impact priority status created_at updated_at deleted change_type planned_start_date
          planned_end_date workspace_id subject description description_text category sub_category item_category
          is_editable requester status_name priority_name planned_effort due_by associated_problem_count associated_incident_count)
      end
      let(:requester_expected_keys) { %w(id name email mobile phone deleted forgotten helpdesk_agent job_title vip_user location_id location_name avatar_url) }

      it 'renders initiating_change_preview view' do
        change = create_change(change_params)
        change.status = Itil::ChangeConstants::CLOSED
        allow(change.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
        json = Change::ChangeBlueprint.render_as_json(change, view: :initiating_change_preview, include: 'requester')
        expect(json.keys).to match_array(expected_keys)
      end

      it 'renders initiating_change_preview requester view' do
        change = create_change(change_params)
        change.status = Itil::ChangeConstants::CLOSED
        allow(change.sla_service).to receive(:sla_enabled_for_self?).and_return(true)
        json = Change::ChangeBlueprint.render_as_json(change, view: :initiating_change_preview, include: 'requester')
        expect(json['requester'].keys).to match_array(requester_expected_keys)
      end
    end
  end

  describe '#sla_policy_for_change?' do
    before_all do
      @account.clear_change_fields_from_cache
    end
    it 'should send sla_status in the json if sla is enabled' do
      allow(Account.current).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change(change_params)
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      json[:sla_status].should be_present
    end

    it 'should not send sla_status in the json if sla is not enabled' do
      allow(Account.current).to receive(:change_sla_policy_enabled?).and_return(false)
      change = create_change(change_params)
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      json[:sla_status].should_not be_present
    end

    it 'should send within_sla in sla_status if status is not closed and sla is enabled' do
      allow(Account.current).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change(change_params)
      change.status = Itil::ChangeConstants::OPEN
      change.due_by = Time.zone.now + 1.day
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::WITHIN_SLA)
    end

    it 'should send within_sla in sla_status if status is closed and less than due by and sla is enabled' do
      allow(Account.current).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change(change_params)
      change.status = Itil::ChangeConstants::CLOSED
      change.change_state.closed_at = Time.zone.now
      change.due_by = Time.zone.now + 1.day
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::WITHIN_SLA)
    end

    it 'should send within_sla if status if status is closed and closed_at is nil and current time is less than due_by' do
      allow(Account.current).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change(change_params)
      change.status = Itil::ChangeConstants::CLOSED
      change.change_state.closed_at = nil
      change.due_by = Time.zone.now + 1.day
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::WITHIN_SLA)
    end

    it 'should send sla_violated if status is closed and closed_at is nil and current time is greater than due_by' do
      allow(Account.current).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change(change_params)
      change.status = Itil::ChangeConstants::CLOSED
      change.change_state.closed_at = nil
      change.due_by = Time.zone.now - 1.day
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::SLA_VIOLATED)
    end

    it 'should send nil in sla_status if due_by is nil' do
      allow(Account.current).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change(change_params)
      change.due_by = nil
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(nil)
    end

    it 'should send sla_violated if status is closed and closed_at is not nil and is lesser than due_by' do
      allow(Account.current).to receive(:change_sla_policy_enabled?).and_return(true)
      change = create_change(change_params)
      change.status = Itil::ChangeConstants::CLOSED
      change.change_state.closed_at = Time.zone.now - 1.day
      change.due_by = Time.zone.now - 2.days
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::SLA_VIOLATED)
    end

    it 'should send resolution_time_by_bhrs in the json' do
      change = create_change(change_params)
      change.change_state.resolution_time_by_bhrs = 1
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      json[:resolution_time_by_bhrs].should be_present
    end

    it 'should send resolution_time_by_bhrs as 0 if resolution_time_by_bhrs is nil and status is closed' do
      change = create_change(change_params)
      change.status = Itil::ChangeConstants::CLOSED
      change.change_state.resolution_time_by_bhrs = nil
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:resolution_time_by_bhrs]).to eq(0)
    end

    it 'should send resolution_time_by_bhrs as nil if resolution_time_by_bhrs is nil and status is not closed' do
      change = create_change(change_params)
      change.status = Itil::ChangeConstants::OPEN
      change.change_state.resolution_time_by_bhrs = nil
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:resolution_time_by_bhrs]).to eq(nil)
    end

    it 'should send sla_timer_stopped_at in the json' do
      change = create_change(change_params)
      change.change_state.sla_timer_stopped_at = Time.zone.now
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      json[:sla_timer_stopped_at].should be_present
    end

    it 'should send sla_timer_stopped_at as nil if sla_timer_stopped_at is nil' do
      change = create_change(change_params)
      change.change_state.sla_timer_stopped_at = nil
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:sla_timer_stopped_at]).to eq(nil)
    end

    it 'should send sla_timer_stopped_at as nil if change_state is nil' do
      change = create_change(change_params)
      change.change_state = nil
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_heavy_fields)
      expect(json[:sla_timer_stopped_at]).to eq(nil)
    end
  end

  describe 'JSON render' do
    it 'should list changes with HTML tags removed' do
      User.first.make_current
      change = create_change(change_params)
      change.change_body.description = '<div style=\"font-family: -apple-system,BlinkMacSystemFont,Segoe UI,Roboto,Helvetica Neue,Arial,sans-serif; font-size: 14px; \"><p dir=\"ltr\">Test Change&nbsp;&nbsp;</p></div>'
      change.save
      json = Change::ChangeBlueprint.render_as_json(change, view: :table_ui_private)
      expect(json['description_text'].tr("\u00A0", ' ')).to eq('Test Change  ')
    end

    it 'should send change_window in central_associations view' do
      change = create_change(change_params)
      maintenance_window = create_change_window
      change.change_window = maintenance_window
      create_change_window({type: :blackout_window})
      change.save
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_associations)
      json[:maintenance_window].should be_present
      json[:blackout_window].should be_present
    end
  end

  context 'approval status updated at column' do
    it 'should send approval status updated at column in central payload' do
      primary_workspace = create_workspaces({name: 'IT', template_type: 1, display_id: 2})
      primary_workspace.make_current
      change = create_change(change_params.merge({workspace_id: primary_workspace.display_id}))
      approval = create_approval(approvable: change, member_id: @agent.id, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      approval.remark = nil
      approval.save!
      change.reload
      json = Change::ChangeBlueprint.render_as_hash(change, view: :central_skeleton)
      expect(json.keys).to include(:approval_status_updated_at)
      expect(json.dig(:approval_status_updated_at)).should_not be_nil
    end
  end

  def change_params
    subject = Faker::Lorem.words(number: 10).join(' ')
    email = Faker::Internet.email
    @create_group ||= create_group_with_agents(@account, agent_list: ([@agent.id]))
    params_hash = { email: email, subject: subject, priority: 1, status: 1, change_type: 1, impact: 1, risk: 1, planned_start_date: '2018-01-10T00:00:00Z', planned_end_date: '2018-01-11T00:00:00Z' }
    params_hash
  end

  def create_change_window(args = {})
    event = @account.change_events.create(event_type: ((Itil::ChangeEvent::EVENT_TYPES[args[:type]] or 1)))
    event.change_windows.create(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.words(number: 20).join(' '), locked: args[:locked], start_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.zone.now + 1.hour).strftime('%d-%m-%Y,%I:%M %p'), last_updated_by: @account.users.first.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
  end
end
