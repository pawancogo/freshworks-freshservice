# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/itam/spec/helpers/itam/associated_cis_test_helper')

RSpec.describe Helpdesk::Ticket, type: :model do
  include TicketHelper
  include GroupHelper
  include WorkspacesHelper
  include SlaHelper
  include Itam::AssociatedCisTestHelper
  include EmailConfigsHelper

  let_it_be(:account) { @account }
  let_it_be(:ticket) { account.tickets.first }

  before_all do
    account.make_current
  end

  describe 'set_bh_policy' do

    let(:business_calendar) { double(id: 1) }
    let(:tkt_sla_policy) { account.sla_policies.ticket.first }
    let(:sla_detail) { tkt_sla_policy.sla_details.find_by(priority: ticket.priority) }

    before do
      allow(ticket.sla_policy.sla_details).to receive(:find_by).with(priority: ticket.priority).and_return(sla_detail)
    end

    it 'does not set the business calendar id if the account itsm_new_dueby_calculation not enabled' do
      ticket.business_calendar_id = nil
      ticket.set_bh_policy
      expect(ticket.business_calendar_id).to be_nil
    end

    it 'sets the business calendar id if the account has itsm_new_dueby_calculation enabled and the sla policy has override_bhrs set to false' do
      allow(sla_detail).to receive(:override_bhrs).and_return(false)
      allow(BusinessCalendar).to receive(:matching_calendar).and_return(business_calendar)
      account.enable_itsm_new_dueby_condition!
      ticket.business_calendar_id = nil
      ticket.set_bh_policy
      expect(ticket.business_calendar_id).to be_present
    end

    it 'does not set the business calendar id if the account has itsm_new_dueby_calculation enabled and the sla policy has override_bhrs set to true' do
      allow(sla_detail).to receive(:override_bhrs).and_return(true)
      allow(BusinessCalendar).to receive(:matching_calendar).and_return(business_calendar)
      account.enable_itsm_new_dueby_condition!
      ticket.business_calendar_id = nil
      ticket.set_bh_policy
      expect(ticket.business_calendar_id).to be_nil
    end

    it 'does not set the business calendar id if the manual sla is set as true when itsm_new_dueby_calculation is enabled' do
      ticket.business_calendar_id = nil
      allow(ticket).to receive(:manual_sla?).and_return(true)
      account.enable_itsm_new_dueby_condition!
      ticket.set_bh_policy
      expect(ticket.business_calendar_id).to be_nil
    end
  end

  describe 'condition_for_dueby?' do
    context 'when account has itsm_new_dueby_condition not enabled' do
      before do
        account.clear_itsm_new_dueby_condition!
      end

      it 'should return true for any ticket update - department_id changed' do
        allow(ticket).to receive(:department_id_changed?).and_return(true)
        expect(ticket.send(:condition_for_dueby?)).to be true
      end

      it 'should return true if there is any ticket update - agent assigned' do
        allow(ticket).to receive(:responder_id_changed?).and_return(true)
        expect(ticket.send(:condition_for_dueby?)).to be true
      end

      it 'should return true if there is any ticket update - ticket type changed' do
        allow(ticket).to receive(:ticket_type_changed?).and_return(true)
        expect(ticket.send(:condition_for_dueby?)).to be true
      end
    end

    context 'when account has itsm_new_dueby_condition enabled' do
      before do
        account.enable_itsm_new_dueby_condition!
      end

      it 'should return false if there is no change in sla impacting attributes - department id changed' do
        allow(ticket).to receive(:department_id_changed?).and_return(true)
        expect(ticket.send(:condition_for_dueby?)).to be false
      end

      it 'should return false if there is no change in sla impacting attributes - agent assigned' do
        allow(ticket).to receive(:responder_id_changed?).and_return(true)
        expect(ticket.send(:condition_for_dueby?)).to be false
      end

      it 'should return false if there is no change in sla impacting attributes - ticket type changed' do
        allow(ticket).to receive(:ticket_type_changed?).and_return(true)
        expect(ticket.send(:condition_for_dueby?)).to be false
      end

      it 'should return true if there is any change in sla impacting attributes - priority changed' do
        allow(ticket).to receive(:priority_changed?).and_return(true)
        expect(ticket.send(:condition_for_dueby?)).to be true
      end

      it 'should return true if there is any change in sla impacting attributes - sla policy id changed' do
        allow(ticket.schema_less_ticket).to receive(:sla_policy_id_changed?).and_return(true)
        expect(ticket.send(:condition_for_dueby?)).to be true
      end

      it 'should return true if there is any change in sla impacting attributes - business calendar id changed' do
        allow(ticket.schema_less_ticket).to receive(:business_calendar_id_changed?).and_return(true)
        expect(ticket.send(:condition_for_dueby?)).to be true
      end

      it 'should return true if there is any change in sla impacting attributes - status changed' do
        allow(ticket).to receive(:status_changed?).and_return(true)
        allow(ticket).to receive(:off_to_on_or_resolved_status?).and_return(true)
        expect(ticket.send(:condition_for_dueby?)).to be true
      end
    end
  end

  describe 'SLA timer status callback methods' do
    context '#previous_state_was_resolved_or_closed_state?' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Ticket status changed from RESOLVED
      # Impact: SLA timer calculation accuracy
      it 'returns true when previous status was RESOLVED' do
        ticket.instance_variable_set(:@model_changes, { status: [Helpdesk::Ticket::RESOLVED, Helpdesk::Ticket::OPEN] })
        expect(ticket.send(:previous_state_was_resolved_or_closed_state?)).to be true
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Ticket status changed from CLOSED
      # Impact: SLA timer calculation accuracy
      it 'returns true when previous status was CLOSED' do
        ticket.instance_variable_set(:@model_changes, { status: [Helpdesk::Ticket::CLOSED, Helpdesk::Ticket::OPEN] })
        expect(ticket.send(:previous_state_was_resolved_or_closed_state?)).to be true
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Ticket status changed from non-resolved/closed status
      # Impact: SLA timer calculation accuracy
      it 'returns false when previous status was neither RESOLVED nor CLOSED' do
        ticket.instance_variable_set(:@model_changes, { status: [Helpdesk::Ticket::OPEN, Helpdesk::Ticket::RESOLVED] })
        expect(ticket.send(:previous_state_was_resolved_or_closed_state?)).to be false
      end

    end

    context '#changed_from_sla_timer_stopped_status_to_closed_or_resolved?' do
      let(:sla_stop_status) { Helpdesk::Ticket::PENDING }
      let(:non_sla_stop_status) { Helpdesk::Ticket::OPEN }

      before do
        # Mock ticket status objects to control SLA timer behavior
        allow(account).to receive(:ticket_status_objects_by_key).and_return({
          sla_stop_status => double(stop_sla_timer?: true),
          non_sla_stop_status => double(stop_sla_timer?: false)
        })
        # Mock ticket_status to return appropriate status
        allow(ticket).to receive(:ticket_status).and_return(
          double(status_id: Helpdesk::Ticket::RESOLVED)
        )
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Status changed from SLA-stopped to RESOLVED (not from resolved/closed)
      # Impact: SLA timer calculation for proper due date updates
      it 'returns true when changing from SLA-stopped status to resolved and previous state was not resolved/closed' do
        ticket.instance_variable_set(:@model_changes, { status: [sla_stop_status, Helpdesk::Ticket::RESOLVED] })
        expect(ticket.send(:changed_from_sla_timer_stopped_status_to_closed_or_resolved?)).to be true
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Status changed from RESOLVED to CLOSED (both resolved/closed states)
      # Impact: SLA timer calculation - should not trigger recalculation
      it 'returns false when changing from resolved/closed to another resolved/closed state' do
        ticket.instance_variable_set(:@model_changes, { status: [Helpdesk::Ticket::RESOLVED, Helpdesk::Ticket::CLOSED] })
        expect(ticket.send(:changed_from_sla_timer_stopped_status_to_closed_or_resolved?)).to be false
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Status changed from non-SLA-stopped status to resolved
      # Impact: SLA timer calculation - should not trigger this specific logic
      it 'returns false when changing from non-SLA-stopped status to resolved' do
        ticket.instance_variable_set(:@model_changes, { status: [non_sla_stop_status, Helpdesk::Ticket::RESOLVED] })
        expect(ticket.send(:changed_from_sla_timer_stopped_status_to_closed_or_resolved?)).to be false
      end

      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Status changed to non-resolved/closed status
      # Impact: SLA timer calculation - should not trigger
      it 'returns false when not changing to resolved or closed status' do
        allow(ticket).to receive(:ticket_status).and_return(
          double(status_id: Helpdesk::Ticket::OPEN)
        )
        ticket.instance_variable_set(:@model_changes, { status: [sla_stop_status, Helpdesk::Ticket::OPEN] })
        expect(ticket.send(:changed_from_sla_timer_stopped_status_to_closed_or_resolved?)).to be false
      end
    end

    context '#closed_to_resolved_now?' do
      # Use a new in-memory ticket to avoid triggering account/ticket loading (and subscription setup)
      # when running these examples in isolation or when before_all transaction is rolled back.
      let(:ticket_for_predicate) { Helpdesk::Ticket.new }

      # Scenario: Status changed from CLOSED to RESOLVED (used by update_ticket_states to reset ticket states)
      it 'returns true when status changed from CLOSED to RESOLVED' do
        allow(ticket_for_predicate).to receive(:resolved?).and_return(true)
        ticket_for_predicate.instance_variable_set(:@model_changes, { status: [Helpdesk::Ticket::CLOSED, Helpdesk::Ticket::RESOLVED] })
        expect(ticket_for_predicate.send(:closed_to_resolved_now?)).to be true
      end

      it 'returns false when status did not change' do
        ticket_for_predicate.instance_variable_set(:@model_changes, {})
        expect(ticket_for_predicate.send(:closed_to_resolved_now?)).to be false
      end

      it 'returns false when status changed to RESOLVED but previous status was not CLOSED' do
        allow(ticket_for_predicate).to receive(:resolved?).and_return(true)
        ticket_for_predicate.instance_variable_set(:@model_changes, { status: [Helpdesk::Ticket::OPEN, Helpdesk::Ticket::RESOLVED] })
        expect(ticket_for_predicate.send(:closed_to_resolved_now?)).to be false
      end

      it 'returns false when status key is not in model_changes' do
        allow(ticket_for_predicate).to receive(:resolved?).and_return(true)
        ticket_for_predicate.instance_variable_set(:@model_changes, { group_id: [1, 2] })
        expect(ticket_for_predicate.send(:closed_to_resolved_now?)).to be false
      end

      it 'returns false when current status is not resolved' do
        allow(ticket_for_predicate).to receive(:resolved?).and_return(false)
        ticket_for_predicate.instance_variable_set(:@model_changes, { status: [Helpdesk::Ticket::CLOSED, Helpdesk::Ticket::RESOLVED] })
        expect(ticket_for_predicate.send(:closed_to_resolved_now?)).to be false
      end
    end

    context '#apply_reopen_or_resolved_states and CLOSED → RESOLVED via #apply_status_changes' do
      it 'sets ticket_states.opened_at when reopening from resolved to open' do
        reopen_ticket = create_ticket({ status: Helpdesk::Ticket::OPEN }, account.groups.first)
        reopen_ticket.reload
        reopen_ticket.instance_variable_set(:@model_changes, { status: [Helpdesk::Ticket::RESOLVED, Helpdesk::Ticket::OPEN] })
        expect(reopen_ticket.send(:reopened_now?)).to be(true)

        reopen_ticket.send(:apply_reopen_or_resolved_states)

        expect(reopen_ticket.ticket_states.opened_at).to be_within(2.seconds).of(Time.zone.now)
      end

      it 'clears stale closed/resolved timestamps and sets a fresh resolved_at for CLOSED to RESOLVED transition' do
        resolved_ticket = create_ticket({ status: Helpdesk::Ticket::RESOLVED }, account.groups.first)
        old_resolved_at = 2.hours.ago
        old_closed_at = 1.hour.ago
        resolved_ticket.ticket_states.update!(resolved_at: old_resolved_at, closed_at: old_closed_at)
        resolved_ticket.reload
        resolved_ticket.instance_variable_set(:@model_changes, { status: [Helpdesk::Ticket::CLOSED, Helpdesk::Ticket::RESOLVED] })
        expect(resolved_ticket.send(:closed_to_resolved_now?)).to be(true)
        expect(resolved_ticket.send(:reopened_now?)).to be(false)

        resolved_ticket.send(:apply_status_changes)

        expect(resolved_ticket.ticket_states.closed_at).to be_nil
        expect(resolved_ticket.ticket_states.resolved_time_was).to be_within(1.second).of(old_resolved_at)
        expect(resolved_ticket.ticket_states.resolved_at).to be_within(2.seconds).of(Time.zone.now)
      end
    end
  end

  describe '#set_email_config_group_id callback' do
    let_it_be(:test_group) { @account.groups.first }

    context 'email config group assignment during ticket creation' do
      let(:email_config_with_group) { double('EmailConfig', group_id: test_group.id) }

      before do
        allow(ticket).to receive(:email_config).and_return(email_config_with_group)
      end

      it 'assigns group_id from email_config when group_id is nil during create' do
        ticket.group_id = nil
        ticket.send(:set_email_config_group_id)
        expect(ticket.group_id).to eq(test_group.id)
      end

      it 'does not override existing group_id' do
        existing_group = @account.groups.last
        ticket.group_id = existing_group.id
        ticket.send(:set_email_config_group_id)
        expect(ticket.group_id).to eq(existing_group.id)
      end
    end

    context 'when email_config is nil' do
      before do
        allow(ticket).to receive(:email_config).and_return(nil)
      end

      it 'does not assign group_id when email_config is nil' do
        ticket.group_id = nil
        ticket.send(:set_email_config_group_id)
        expect(ticket.group_id).to be_nil
      end
    end

    context 'when email_config exists but has no group_id' do
      let(:email_config_without_group) { double('EmailConfig', group_id: nil) }

      before do
        allow(ticket).to receive(:email_config).and_return(email_config_without_group)
      end

      it 'does not assign group_id when email_config.group_id is nil' do
        ticket.group_id = nil
        ticket.send(:set_email_config_group_id)
        expect(ticket.group_id).to be_nil
      end
    end

    context 'email config group assignment through actual callback execution' do
      before_all do
        @email_config_with_group = create_email_config({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        @email_config_with_group.group_id = test_group.id
        @email_config_with_group.save!
      end

      it 'assigns group_id from email_config during actual ticket creation' do
        # Create ticket without group_id, triggering the actual callback
        new_ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })

        # Mock email_config association if needed
        allow(new_ticket).to receive(:email_config).and_return(@email_config_with_group)

        expect(new_ticket).to receive(:set_email_config_group_id).and_call_original

        # This should trigger the actual callback chain
        new_ticket.save!

        expect(new_ticket.group_id).to eq(test_group.id)
      end

      it 'does not assign during update operation through actual callback' do
        # Create ticket first
        existing_ticket = create_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })

        allow(existing_ticket).to receive(:email_config).and_return(@email_config_with_group)

        expect(existing_ticket).not_to receive(:set_email_config_group_id)

        # Update should not trigger the assignment
        existing_ticket.update!(subject: 'Updated subject')

        expect(existing_ticket.group_id).to be_nil
      end
    end
  end

  describe '#change_resolution_time_by_bhrs' do
    let(:tkt_sla_policy) { account.sla_policies.ticket.first }
    let(:business_calendar) { double(id: 1) }
    let(:sla_detail) { tkt_sla_policy.sla_details.find_by(priority: ticket.priority) }
    let(:ticket_states) { double('TicketStates', resolution_time_by_bhrs: 0, :resolution_time_by_bhrs= => nil) }
    let(:to_time) { Time.current }
    let(:from_time) { 1.hour.ago }
    let(:test_group) { @account.groups.first }

    before do
      allow(ticket).to receive(:ticket_states).and_return(ticket_states)
      allow(ticket).to receive(:sla_policy).and_return(tkt_sla_policy)
      allow(ticket).to receive(:schema_less_ticket).and_return(double('SchemaLessTicket',
        sla_policy_id_changed?: false,
        business_calendar_id_changed?: false,
        business_calendar_id_was: nil
      ))
      allow(tkt_sla_policy).to receive(:sla_details).and_return(double('SlaDetails', where: double(first: sla_detail)))
      allow(ticket).to receive(:via_ws_migration_tool?).and_return(false)
      allow(ticket).to receive(:workspace).and_return(double('Workspace', sla_policies: double(ticket_default: tkt_sla_policy)))
    end

    context 'from_time fallback logic' do
      # Classification: High Importance
      # Type: Edge Case - nil from_time handling
      # Scenario: from_time is nil, should fallback to created_at
      # Impact: Ensures resolution time calculation uses correct baseline when from_time is not provided
      it 'uses created_at when from_time is nil' do
        ticket.created_at = 2.hours.ago
        allow(sla_detail).to receive(:override_bhrs).and_return(true)
        ticket.send(:change_resolution_time_by_bhrs, nil, to_time)
        # Verify that the time difference is calculated from created_at
        expected_time = (to_time - ticket.created_at).round
        expect(ticket_states).to have_received(:resolution_time_by_bhrs=).with(expected_time)
      end

      # Classification: High Importance
      # Type: Edge Case - double nil fallback
      # Scenario: both from_time and created_at are nil, should fallback to to_time
      # Impact: Ensures resolution time calculation doesn't fail even in edge cases
      it 'uses to_time when both from_time and created_at are nil' do
        allow(ticket).to receive(:created_at).and_return(nil)
        allow(sla_detail).to receive(:override_bhrs).and_return(true)
        ticket.send(:change_resolution_time_by_bhrs, nil, to_time)
        # When from_time equals to_time, difference should be 0
        expect(ticket_states).to have_received(:resolution_time_by_bhrs=).with(0)
      end

      # Classification: High Importance
      # Type: Happy Path
      # Scenario: from_time is provided, should use the provided value
      # Impact: Ensures normal flow works correctly when all parameters are provided
      it 'uses provided from_time when it is not nil' do
        allow(sla_detail).to receive(:override_bhrs).and_return(true)
        provided_from_time = 3.hours.ago
        ticket.send(:change_resolution_time_by_bhrs, provided_from_time, to_time)
        expected_time = (to_time - provided_from_time).round
        expect(ticket_states).to have_received(:resolution_time_by_bhrs=).with(expected_time)
      end
    end

    context 'priority_for_sla_calc logic' do
      let(:current_priority) { 2 }
      let(:previous_priority) { 1 }
      before do
        allow(ticket).to receive(:priority).and_return(current_priority)
        allow(ticket).to receive(:priority_was).and_return(previous_priority)
      end

      # Classification: High Importance
      # Type: Happy Path - priority changed scenario
      # Scenario: priority has changed during ticket update
      # Impact: Uses previous priority for SLA calculation to maintain consistency
      it 'uses priority_was when priority has changed' do
        allow(ticket).to receive(:priority_changed?).and_return(true)
        allow(sla_detail).to receive(:override_bhrs).and_return(true)
        # Create expectation that sla_details will be queried with priority_was
        expect(tkt_sla_policy.sla_details).to receive(:where).with(priority: previous_priority).and_return(double(first: sla_detail))
        ticket.send(:change_resolution_time_by_bhrs, from_time, to_time)
      end

      # Classification: High Importance
      # Type: Happy Path - priority not changed scenario
      # Scenario: priority remains the same
      # Impact: Uses current priority for SLA calculation
      it 'uses current priority when priority has not changed' do
        allow(ticket).to receive(:priority_changed?).and_return(false)
        allow(sla_detail).to receive(:override_bhrs).and_return(true)
        # Create expectation that sla_details will be queried with current priority
        expect(tkt_sla_policy.sla_details).to receive(:where).with(priority: current_priority).and_return(double(first: sla_detail))
        ticket.send(:change_resolution_time_by_bhrs, from_time, to_time)
      end
    end

    context 'override_bhrs conditional logic (lines 434-436)' do
      # Classification: High Importance
      # Type: Happy Path - override business hours enabled
      # Scenario: SLA policy has override_bhrs set to true
      # Impact: Uses simple time calculation instead of business hours
      it 'calculates simple time difference when override_bhrs is true' do
        allow(sla_detail).to receive(:override_bhrs).and_return(true)
        allow(ticket).to receive(:priority_changed?).and_return(false)
        ticket.send(:change_resolution_time_by_bhrs, from_time, to_time)
        expected_time = (to_time - from_time).round
        expect(ticket_states).to have_received(:resolution_time_by_bhrs=).with(expected_time)
      end

      # Classification: High Importance
      # Type: Happy Path - override business hours disabled
      # Scenario: SLA policy has override_bhrs set to false
      # Impact: Uses business calendar for time calculation
      it 'uses business calendar calculation when override_bhrs is false' do
        allow(sla_detail).to receive(:override_bhrs).and_return(false)
        allow(ticket).to receive(:priority_changed?).and_return(false)
        allow(ticket).to receive(:group_id_changed?).and_return(false)
        allow(ticket).to receive(:group).and_return(test_group)
        allow(ticket).to receive(:business_hour).and_return(double('BusinessCalendar'))
        business_hrs_result = 1800 # 30 minutes in seconds
        allow(ticket_states).to receive(:business_hrs_calculation).and_return(business_hrs_result)
        expect(BusinessCalendar).to receive(:execute).with(test_group, ticket).and_yield
        ticket.send(:change_resolution_time_by_bhrs, from_time, to_time)
        expect(ticket_states).to have_received(:resolution_time_by_bhrs=).with(business_hrs_result)
      end

      # Classification: Medium Importance
      # Type: Edge Case - calculation error handling
      # Scenario: Time calculation raises an exception when override_bhrs is true
      # Impact: Should rescue and set updated_time to 0
      it 'rescues calculation errors and uses 0 when override_bhrs is true' do
        allow(sla_detail).to receive(:override_bhrs).and_return(true)
        allow(ticket).to receive(:priority_changed?).and_return(false)
        # Make the time calculation raise an error
        allow(to_time).to receive(:-).and_raise(StandardError.new('Time calculation error'))
        ticket.send(:change_resolution_time_by_bhrs, from_time, to_time)
        # Should fallback to 0 due to rescue
        expect(ticket_states).to have_received(:resolution_time_by_bhrs=).with(0)
      end
    end
  end

  describe '#update_service_health' do
    let(:service_double) { instance_double(Itam::Utils::ApiClientService) }
    let(:impacted_service_id) { 10 }
    let(:route) { Itam::AuthGateway::Device42Core::Constants::ENDPOINTS.fetch(:business_services) }

    before do
      @account.enable_itam_powered_from_device42!
      allow(Itam::Utils::ApiClientService).to receive(:new).and_return(service_double)
      health_status_update_mock = stub_update_business_service_channel_api
      allow(service_double).to receive(:post).and_return(health_status_update_mock)
      response_body = { 'businessapps': [{ 'businessapp_id': 1, 'name': 'App 1' }] }
      stub_list_config_items_channel_api(response_body)
      allow(service_double).to receive(:get).and_return(response_body)
      @account.device42_cmdb_requests.create(item_id: impacted_service_id, requestable_type: 'Helpdesk::Ticket', requestable_id: ticket.id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser])
    end

    it 'checks if health status update is required and updates the impacted service health status upon ticket update' do
      operational_status = Itam::Constants::BUSINESS_SERVICE_HEALTH_STATUSES[:operational]
      expected_payload_value = {id: impacted_service_id, health_status: operational_status}
      expected_body = URI.encode_www_form(expected_payload_value)
      form_headers = { 'Content-Type' => Itam::AuthGateway::Device42Core::Constants::CONTENT_TYPES[:form] }

      Sidekiq::Testing.inline! { ticket.update!(status: ::Ticket::TicketField::TicketStatus::PENDING) }
      expect(service_double).to have_received(:post).with(expected_body, route, form_headers)
    end

    it 'does not attempt to update health status for impacted service if they are absent' do
      @account.device42_cmdb_requests.destroy_all
      Itam::BusinessService::ServiceHealthStatusUpdaterWorker.clear
      ticket.update!(status: ::Ticket::TicketField::TicketStatus::PENDING)
      expect(Itam::BusinessService::ServiceHealthStatusUpdaterWorker.jobs).to be_empty
    end
  end

  describe '#enqueue_ia_worker_if_group_changed_by_supervisor' do
    let(:ia_ticket) { account.tickets.first || create_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id }, account.groups.first) }
    let(:enqueuer) { instance_double(Workflow::IntelligentAssignmentEnqueuer, call: true) }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    context 'when all conditions are met (supervisor execution, group changed, route_iq enabled)' do
      before do
        RequestStore.store[:supervisor_execution] = true
        allow(account).to receive(:route_iq_enabled?).and_return(true)
        allow(account).to receive(:itsm_irp_group_trigger?).and_return(true)
        allow(ia_ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(Workflow::IntelligentAssignmentEnqueuer).to receive(:new).and_return(enqueuer)
      end

      after do
        RequestStore.delete(:supervisor_execution)
      end

      it 'calls Workflow::IntelligentAssignmentEnqueuer with entity and user: nil' do
        ia_ticket.send(:enqueue_ia_worker_if_group_changed_by_supervisor)

        expect(Workflow::IntelligentAssignmentEnqueuer).to have_received(:new).with(entity: ia_ticket, user: nil)
        expect(enqueuer).to have_received(:call)
      end
    end

    context 'when RequestStore supervisor_execution is not set' do
      before do
        RequestStore.delete(:supervisor_execution)
        allow(account).to receive(:route_iq_enabled?).and_return(true)
        allow(ia_ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(Workflow::IntelligentAssignmentEnqueuer).to receive(:new).and_return(enqueuer)
      end

      it 'does not call IntelligentAssignmentEnqueuer' do
        ia_ticket.send(:enqueue_ia_worker_if_group_changed_by_supervisor)

        expect(Workflow::IntelligentAssignmentEnqueuer).not_to have_received(:new)
      end
    end

    context 'when group_id did not change' do
      before do
        RequestStore.store[:supervisor_execution] = true
        allow(account).to receive(:route_iq_enabled?).and_return(true)
        allow(ia_ticket).to receive(:saved_change_to_group_id?).and_return(false)
        allow(Workflow::IntelligentAssignmentEnqueuer).to receive(:new).and_return(enqueuer)
      end

      after do
        RequestStore.delete(:supervisor_execution)
      end

      it 'does not call IntelligentAssignmentEnqueuer' do
        ia_ticket.send(:enqueue_ia_worker_if_group_changed_by_supervisor)

        expect(Workflow::IntelligentAssignmentEnqueuer).not_to have_received(:new)
      end
    end

    context 'when route_iq is disabled for account' do
      before do
        RequestStore.store[:supervisor_execution] = true
        allow(account).to receive(:route_iq_enabled?).and_return(false)
        allow(ia_ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(Workflow::IntelligentAssignmentEnqueuer).to receive(:new).and_return(enqueuer)
      end

      after do
        RequestStore.delete(:supervisor_execution)
      end

      it 'does not call IntelligentAssignmentEnqueuer' do
        ia_ticket.send(:enqueue_ia_worker_if_group_changed_by_supervisor)

        expect(Workflow::IntelligentAssignmentEnqueuer).not_to have_received(:new)
      end
    end

    context 'when supervisor_execution is false' do
      before do
        RequestStore.store[:supervisor_execution] = false
        allow(account).to receive(:route_iq_enabled?).and_return(true)
        allow(ia_ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(Workflow::IntelligentAssignmentEnqueuer).to receive(:new).and_return(enqueuer)
      end

      after do
        RequestStore.delete(:supervisor_execution)
      end

      it 'does not call IntelligentAssignmentEnqueuer' do
        ia_ticket.send(:enqueue_ia_worker_if_group_changed_by_supervisor)

        expect(Workflow::IntelligentAssignmentEnqueuer).not_to have_received(:new)
      end
    end

    context 'when itsm_irp_group_trigger? is false' do
      before do
        RequestStore.store[:supervisor_execution] = true
        allow(account).to receive(:route_iq_enabled?).and_return(true)
        allow(account).to receive(:itsm_irp_group_trigger?).and_return(false)
        allow(ia_ticket).to receive(:saved_change_to_group_id?).and_return(true)
        allow(Workflow::IntelligentAssignmentEnqueuer).to receive(:new).and_return(enqueuer)
      end

      after do
        RequestStore.delete(:supervisor_execution)
      end

      it 'does not call IntelligentAssignmentEnqueuer' do
        ia_ticket.send(:enqueue_ia_worker_if_group_changed_by_supervisor)

        expect(Workflow::IntelligentAssignmentEnqueuer).not_to have_received(:new)
      end
    end
  end

  describe '#set_default_values with auto_assign_group_from_email_config' do
    let_it_be(:test_group) { @account.groups.first }
    let(:redis_key) { Redis::RedisKeys::AUTO_ASSIGN_GROUP_FROM_EMAIL }

    after do
      # Clean up Redis key after each test
      BaseRedis.remove_key(redis_key)
    end

    context 'when Redis flag is enabled (key exists)' do
      before do
        # Enable the feature by setting Redis key
        BaseRedis.set_key(redis_key, '1')
        # Allow other MemoizeUntil.min calls to work normally
        allow(MemoizeUntil).to receive(:min).and_call_original
        # Stub only our specific key to bypass caching
        allow(MemoizeUntil).to receive(:min).with(:auto_assign_group_from_email_config) do
          BaseRedis.key_exists?(redis_key)
        end
      end

      context 'with valid email_config' do
        let(:email_config_with_group) { double('EmailConfig', group_id: test_group.id) }

        it 'assigns group_id from email_config when group_id is nil' do
          new_ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id })
          new_ticket.group_id = nil
          allow(new_ticket).to receive(:email_config).and_return(email_config_with_group)

          new_ticket.send(:set_default_values)

          expect(new_ticket.group_id).to eq(test_group.id)
        end

        it 'does not override existing group_id' do
          existing_group = @account.groups.last
          new_ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id })
          new_ticket.group_id = existing_group.id
          allow(new_ticket).to receive(:email_config).and_return(email_config_with_group)

          new_ticket.send(:set_default_values)

          expect(new_ticket.group_id).to eq(existing_group.id)
        end

        it 'uses safe navigation and handles nil email_config gracefully' do
          new_ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id })
          new_ticket.group_id = nil
          allow(new_ticket).to receive(:email_config).and_return(nil)

          expect { new_ticket.send(:set_default_values) }.not_to raise_error
          expect(new_ticket.group_id).to be_nil
        end
      end

      context 'when email_config exists but has no group_id' do
        let(:email_config_without_group) { double('EmailConfig', group_id: nil) }

        it 'does not assign group_id when email_config.group_id is nil' do
          new_ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id })
          new_ticket.group_id = nil
          allow(new_ticket).to receive(:email_config).and_return(email_config_without_group)

          new_ticket.send(:set_default_values)

          expect(new_ticket.group_id).to be_nil
        end
      end

      it 'verifies auto_assign_group_from_email_config_enabled? returns true' do
        expect(ticket.send(:auto_assign_group_from_email_config_enabled?)).to be true
      end
    end

    context 'when Redis flag is disabled (key does not exist)' do
      before do
        # Ensure key doesn't exist
        BaseRedis.remove_key(redis_key)
        # Allow other MemoizeUntil.min calls to work normally
        allow(MemoizeUntil).to receive(:min).and_call_original
        # Stub only our specific key to bypass caching
        allow(MemoizeUntil).to receive(:min).with(:auto_assign_group_from_email_config) do
          BaseRedis.key_exists?(redis_key)
        end
      end

      it 'does not assign group_id from email_config even when available' do
        email_config_with_group = double('EmailConfig', group_id: test_group.id)
        new_ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id })
        new_ticket.group_id = nil
        allow(new_ticket).to receive(:email_config).and_return(email_config_with_group)

        new_ticket.send(:set_default_values)

        expect(new_ticket.group_id).to be_nil
      end

      it 'verifies auto_assign_group_from_email_config_enabled? returns false' do
        expect(ticket.send(:auto_assign_group_from_email_config_enabled?)).to be false
      end
    end

    context 'integration test with actual ticket creation' do
      before_all do
        @email_config_with_group = create_email_config({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        @email_config_with_group.group_id = test_group.id
        @email_config_with_group.save!
      end

      it 'auto-assigns group during ticket creation when flag is enabled' do
        BaseRedis.set_key(redis_key, '1')
        # Allow other calls, stub our key
        allow(MemoizeUntil).to receive(:min).and_call_original
        allow(MemoizeUntil).to receive(:min).with(:auto_assign_group_from_email_config) do
          BaseRedis.key_exists?(redis_key)
        end

        new_ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id })
        allow(new_ticket).to receive(:email_config).and_return(@email_config_with_group)

        new_ticket.save!

        expect(new_ticket.group_id).to eq(test_group.id)
      end

      it 'does not auto-assign group during ticket creation via default values when flag is disabled but set group via set_email_config_group_id' do
        BaseRedis.remove_key(redis_key)
        # Allow other calls, stub our key
        allow(MemoizeUntil).to receive(:min).and_call_original
        allow(MemoizeUntil).to receive(:min).with(:auto_assign_group_from_email_config) do
          BaseRedis.key_exists?(redis_key)
        end

        new_ticket = build_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id })
        allow(new_ticket).to receive(:email_config).and_return(@email_config_with_group)
        expect(new_ticket).to receive(:set_email_config_group_id).and_call_original
        new_ticket.save!

        expect(new_ticket.group_id).to eq(test_group.id)
      end

      it 'does not update group during ticket update if flag is disabled' do
        BaseRedis.remove_key(redis_key)
        # Allow other calls, stub our key
        allow(MemoizeUntil).to receive(:min).and_call_original
        allow(MemoizeUntil).to receive(:min).with(:auto_assign_group_from_email_config) do
          BaseRedis.key_exists?(redis_key)
        end

        existing_ticket = create_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id })

        allow(existing_ticket).to receive(:email_config).and_return(@email_config_with_group)

        expect(existing_ticket).not_to receive(:set_email_config_group_id)

        # Update should not trigger the assignment
        existing_ticket.update!(subject: 'Updated subject')

        expect(existing_ticket.group_id).to be_nil
      end

      it 'does update group during ticket update if flag is enabled' do
        BaseRedis.set_key(redis_key, '1')
        # Allow other calls, stub our key
        allow(MemoizeUntil).to receive(:min).and_call_original
        allow(MemoizeUntil).to receive(:min).with(:auto_assign_group_from_email_config) do
          BaseRedis.key_exists?(redis_key)
        end

        existing_ticket = create_ticket({ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, requester_id: @agent.id })

        allow(existing_ticket).to receive(:email_config).and_return(@email_config_with_group)

        expect(existing_ticket).not_to receive(:set_email_config_group_id)

        # Update should not trigger the assignment
        existing_ticket.update!(subject: 'Updated subject')

        expect(existing_ticket.group_id).to eq(test_group.id)
      end

    end
  end

  describe '#create_requester' do
    it 'passes portal language into user params when portal is present and source is not email' do
      portal = double('Portal', language: 'es')
      created_user = User.new(account_id: account.id)
      user_create_service = instance_double(UserCreateService, call: created_user)

      allow(WorkspaceStrategies::Helpers::Ticket).to receive(:fetch).and_wrap_original do |m, key|
        ( key == :assign_user_to_workspace? ) ? false : m.call(key)
      end

      allow(ticket).to receive(:can_add_requester?).and_return(true)
      allow(ticket).to receive(:get_portal).and_return(portal)
      allow(ticket).to receive(:source).and_return(TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal])
      allow(ticket).to receive(:email).and_return('new.requester@example.com')
      allow(ticket).to receive(:external_id).and_return(nil)
      allow(ticket).to receive(:phone).and_return(nil)
      allow(ticket).to receive(:name).and_return('New Requester')
      allow(Account.current).to receive(:multiple_portals_itsm_enabled?).and_return(false)

      expect(UserCreateService).to receive(:new).with(
        hash_including(
          user_params: hash_including(language: 'es'),
          portal: portal
        )
      ).and_return(user_create_service)

      ticket.send(:create_requester)

      expect(ticket.requester).to eq(created_user)
    end
  end

  describe '#update_ticket_related_changes updated_at bump (FS-344878)' do
    let(:flexifield_double) do
      instance_double('Helpdesk::Flexifield', present?: true, changed?: false, changes: {})
    end
    let(:empty_additional_data) { double('TicketAdditionalData', changes: {}) }
    let(:changed_additional_data) do
      double('TicketAdditionalData', changes: { 'ffs_01' => [nil, 42] })
    end
    let(:empty_schema_less_ticket) do
      double('SchemaLessTicket', nil?: false, changes: {})
    end
    let(:old_time) { Time.zone.local(2020, 1, 1, 0, 0, 0) }
    let(:frozen_time) { Time.zone.local(2026, 4, 17, 12, 0, 0) }

    before do
      ticket.updated_at = old_time
      allow(Time.zone).to receive(:now).and_return(frozen_time)
      allow(ticket).to receive(:changed?).and_return(false)
      allow(ticket).to receive(:changes).and_return({})
      allow(ticket).to receive(:flexifield).and_return(flexifield_double)
      allow(ticket).to receive(:description_changed).and_return(false)
      allow(ticket).to receive(:non_filterable_data).and_return(nil)
      allow(ticket).to receive(:multi_select_values).and_return(nil)
      allow(ticket).to receive(:additional_data).and_return(empty_additional_data)
      allow(ticket).to receive(:resolution_notes).and_return(nil)
      allow(ticket).to receive(:schema_less_ticket).and_return(empty_schema_less_ticket)
      allow(ticket).to receive(:get_request_for_field_changes).and_return({})
      ticket.instance_variable_set(:@model_changes, {})
    end

    # Classification: High Importance
    # Type: Happy Path - FS-344878 regression coverage
    # Scenario: only a lookup / data-source custom dropdown field changed (value lives on ticket_additional_data)
    # Impact: Without this branch, tickets' `updated_at` never advances for lookup-only updates, breaking the API stats include and the UI "Updated" timestamp.
    it 'advances updated_at when only additional_data changes' do
      allow(ticket).to receive(:additional_data).and_return(changed_additional_data)

      ticket.send(:update_ticket_related_changes)

      expect(ticket.updated_at).to eq(frozen_time)
    end

    # Classification: High Importance
    # Type: Happy Path - existing OR-chain branch must remain covered
    # Scenario: only a flexifield column changed (non-lookup custom fields)
    # Impact: Ensures the pre-existing bump for flexifield changes did not regress with the new OR branch.
    it 'advances updated_at when only flexifield changed' do
      allow(flexifield_double).to receive(:changed?).and_return(true)

      ticket.send(:update_ticket_related_changes)

      expect(ticket.updated_at).to eq(frozen_time)
    end

    # Classification: High Importance
    # Type: Happy Path - existing OR-chain branch must remain covered
    # Scenario: description changed through the bespoke description_changed flag (not a schema column change)
    # Impact: Description-only updates continue to advance the ticket's updated_at.
    it 'advances updated_at when only description_changed is true' do
      allow(ticket).to receive(:description_changed).and_return(true)

      ticket.send(:update_ticket_related_changes)

      expect(ticket.updated_at).to eq(frozen_time)
    end

    # Classification: High Importance
    # Type: Happy Path - existing OR-chain branch must remain covered
    # Scenario: only non_filterable_data (SR ticket fields) changed
    # Impact: Service request non-filterable field updates continue to advance updated_at.
    it 'advances updated_at when only non_filterable_data changes' do
      non_filterable = double('NonFilterableData',
                              model_changes: { 'text_nff_01' => [nil, 'x'] },
                              changes: { 'text_nff_01' => [nil, 'x'] })
      allow(ticket).to receive(:non_filterable_data).and_return(non_filterable)

      ticket.send(:update_ticket_related_changes)

      expect(ticket.updated_at).to eq(frozen_time)
    end

    # Classification: High Importance
    # Type: Happy Path - existing OR-chain branch must remain covered
    # Scenario: only multi_select_values changed (multi-select custom fields)
    # Impact: Multi-select custom field updates continue to advance updated_at.
    it 'advances updated_at when only multi_select_values changes' do
      multi_select = double('MultiSelectValues',
                            model_changes: { 'tags_ms_01' => [[], [1]] })
      allow(ticket).to receive(:multi_select_values).and_return(multi_select)

      ticket.send(:update_ticket_related_changes)

      expect(ticket.updated_at).to eq(frozen_time)
    end

    # SimpleCov: `additional_data&.changes.present?` in `#update_ticket_related_changes` should also be
    # exercised as falsy when earlier `||` operands are false (not only truthy for the FS-344878 path).
    it 'does not bump when additional_data is nil (`additional_data&.changes.present?` falsy)' do
      allow(ticket).to receive(:additional_data).and_return(nil)

      ticket.send(:update_ticket_related_changes)

      expect(ticket.updated_at).to eq(old_time)
    end

    # Classification: High Importance
    # Type: Edge Case - prevent spurious timestamp bumps
    # Scenario: no associated-record changes and no direct column changes (no-op save)
    # Impact: Protects against noisy updated_at churn that would mislead downstream sync, reporting, and cache invalidation.
    it 'does not bump updated_at when no OR-chain branch fires' do
      ticket.send(:update_ticket_related_changes)

      expect(ticket.updated_at).to eq(old_time)
    end

    # Classification: Low Importance
    # Type: Edge Case - guard on `unless self.changed?`
    # Scenario: the ticket itself already has direct column changes; Rails automatic timestamping will handle updated_at
    # Impact: Avoids double-assigning updated_at and clobbering Rails' own timestamp handling when both the row and an associated record changed.
    it 'does not overwrite updated_at when ticket itself is already changed' do
      allow(ticket).to receive(:changed?).and_return(true)
      allow(ticket).to receive(:additional_data).and_return(changed_additional_data)

      ticket.send(:update_ticket_related_changes)

      expect(ticket.updated_at).to eq(old_time)
    end
  end
end
