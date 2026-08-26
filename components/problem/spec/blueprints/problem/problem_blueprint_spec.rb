# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe ::Problem::ProblemBlueprint do
  include Itil::ProblemHelper
  include AttachmentHelper

  before do
    @account.reload
    stub_attachment_virus_check
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    @test_problem = create_problem({status: 2, requester_id: @agent.id, attachments: {
      resource: file,
      description: Faker::Lorem.characters(number: 10)
    } })
  end

  it 'should render central heavy fields' do
    expected_keys = %w(custom_fields description requester_details problem_cause_desc problem_impact_desc problem_symptom_desc planned_start_date planned_end_date planned_effort planned_effort_in_minutes subject display_id human_display_id due_by requester_id owner_id group_id change_id deleted email_config_id import_id known_error department_id category sub_category item_category status impact priority associated_ci_count associated_ticket_count change_requested_at assigned_at closed_at reopened_at id created_at updated_at)
    json = ::Problem::ProblemBlueprint.render_as_json(@test_problem, view: :central_heavy_fields)
    (json.keys & expected_keys).sort.should be_eql(expected_keys.sort)
    central_heavy_fields_value_check(json)
  end

  def central_heavy_fields_value_check(json)
    expect(json['custom_fields'].map { |hash| hash.symbolize_keys }).to eq(@test_problem.custom_field_hash_v2)
  end

  describe 'associated_ticket_count (FS-329456)' do
    # Stubbing `list_incidents` / `archived_tickets` keeps the spec focused on the
    # blueprint contract; fixture-level coverage for ticket archival lives in the
    # ticket-archival integration tests.
    def stub_problem_ticket_counts(problem, live:, archived:)
      live_scope = double('live_tickets_relation', visible: double('visible_tickets_relation', count: live))
      archived_scope = double('archived_tickets_relation', count: archived)
      allow(problem).to receive(:list_incidents).and_return(live_scope)
      allow(problem).to receive(:archived_tickets).and_return(archived_scope)
    end

    it 'returns only live visible tickets when no associated ticket has been archived' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Account without archival or with only live associated tickets produces the live count in the central payload.
      # Impact: Guards the default analytics contract so FreshAnalytics itil_problem.associated_ticket_count matches the UI count for the vast majority of accounts.
      problem = create_problem
      stub_problem_ticket_counts(problem, live: 2, archived: 0)
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:associated_ticket_count]).to eq(2)
    end

    it 'includes archived associated tickets alongside live ones so analytics does not under-count' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Ticket archival flips module_mapping.primary_item_type to Helpdesk::ArchivedDB::Ticket; the central payload must still reflect the real association total.
      # Impact: Prevents the FS-329456 regression where associated_ticket_count in FreshAnalytics drops to the live-only count (0 in the customer repro) after tickets are archived.
      problem = create_problem
      stub_problem_ticket_counts(problem, live: 1, archived: 2)
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:associated_ticket_count]).to eq(3)
    end

    it 'returns only the archived count when every associated ticket has been archived' do
      # Classification: Low Importance
      # Type: Edge Case
      # Scenario: Problem whose live ticket associations have all transitioned to archived should still publish the full count.
      # Impact: Catches the exact customer-reported shape of FS-329456 where all associated tickets are archived and the analytics count would otherwise be zero.
      problem = create_problem
      stub_problem_ticket_counts(problem, live: 0, archived: 2)
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:associated_ticket_count]).to eq(2)
    end
  end

  describe 'sla policy attributes' do
    it 'should send sla_status in the json if sla is enabled' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      problem.status = Itil::ProblemConstants::CLOSED
      problem.problem_state.closed_at = Time.zone.now - 1.day
      problem.due_by = Time.zone.now - 2.days
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::SLA_VIOLATED)
    end

    it 'should not send sla_status in the json if sla is disabled' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(false)
      problem = create_problem
      problem.status = Itil::ProblemConstants::CLOSED
      problem.problem_state.closed_at = Time.zone.now - 1.day
      problem.due_by = Time.zone.now - 2.days
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(nil)
      expect(json.keys).not_to include(:sla_status)
    end

    it 'should send within_sla in sla_status if status is not closed and sla is enabled' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      problem.status = Itil::ProblemConstants::OPEN
      problem.problem_state.closed_at = nil
      problem.due_by = Time.zone.now + 2.days
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::WITHIN_SLA)
    end

    it 'should send within_sla in sla_status if status is closed and less than due by and sla is enabled' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      problem.status = Itil::ProblemConstants::CLOSED
      problem.problem_state.closed_at = Time.zone.now - 1.day
      problem.due_by = Time.zone.now + 2.days
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::WITHIN_SLA)
    end

    it 'should send within_sla if status if status is closed and closed_at is nil and current time is less than due_by' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      problem.status = Itil::ProblemConstants::CLOSED
      problem.problem_state.closed_at = nil
      problem.due_by = Time.zone.now + 2.days
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::WITHIN_SLA)
    end

    it 'should send sla_violated if status is closed and closed_at is nil and current time is greater than due_by' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      problem.status = Itil::ProblemConstants::CLOSED
      problem.problem_state.closed_at = nil
      problem.due_by = Time.zone.now - 2.days
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::SLA_VIOLATED)
    end

    it 'should send nil in sla_status if due_by is nil' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      problem.due_by = nil
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(nil)
    end

    it 'should send sla_violated if status is closed and closed_at is not nil and is lesser than due_by' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      problem.status = Itil::ProblemConstants::CLOSED
      problem.problem_state.closed_at = Time.zone.now - 1.day
      problem.due_by = Time.zone.now - 2.days
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:sla_status]).to eq(Sla::Public::Constants::SLA_VIOLATED)
    end

    it 'should send resolution_time_by_bhrs in the json' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json).to include(:resolution_time_by_bhrs)
    end

    it 'should send resolution_time_by_bhrs as 0 if resolution_time_by_bhrs is nil and status is closed' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      problem.problem_state.resolution_time_by_bhrs = nil
      problem.status = Itil::ProblemConstants::CLOSED
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:resolution_time_by_bhrs]).to eq(0)
    end

    it 'should send resolution_time_by_bhrs as nil if resolution_time_by_bhrs is nil and status is not closed' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      problem.problem_state.resolution_time_by_bhrs = nil
      problem.status = Itil::ProblemConstants::OPEN
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:resolution_time_by_bhrs]).to eq(nil)
    end

    it 'should send sla_timer_stopped_at in the json' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json).to include(:sla_timer_stopped_at)
    end

    it 'should send sla_timer_stopped_at as nil if sla_timer_stopped_at is nil' do
      allow(Account.current).to receive(:problem_sla_policy_enabled?).and_return(true)
      problem = create_problem
      problem.problem_state.sla_timer_stopped_at = nil
      json = ::Problem::ProblemBlueprint.render_as_hash(problem, view: :central_heavy_fields)
      expect(json[:sla_timer_stopped_at]).to eq(nil)
    end
  end
end
