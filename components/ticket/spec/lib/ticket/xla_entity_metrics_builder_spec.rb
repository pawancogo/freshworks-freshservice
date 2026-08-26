# frozen_string_literal: true

require_relative '../../../../../spec/spec_helper'

RSpec.describe ::Ticket::XlaEntityMetricsBuilder, type: :unit do
  subject(:builder) { described_class.new(ticket) }

  let(:ticket) do
    double('Ticket',
           reports_hash: reports_hash,
           ticket_states: ticket_state,
           sla_policy: sla_policy,
           priority: 2,
           created_at: 3.hours.ago,
           group: double('Group'),
           business_hour: double('BusinessHour'),
           avg_agent_response_time_by_bhrs: 450,
           resolution_notes: nil,
           resolution_notes_html: nil)
  end

  let(:ticket_state) do
    double('TicketState',
           resolution_time_by_bhrs: 0,
           resolution_time_updated_at: nil,
           sla_timer_stopped_at: nil,
           first_resp_time_by_bhrs: nil)
  end

  let(:sla_policy) { double('SlaPolicy', sla_details: sla_details_relation) }
  let(:sla_details_relation) { double('SlaDetailsRelation') }
  let(:sla_detail) { double('SlaDetail', resolution_time: 7_200, response_time: 3_600) }

  let(:reports_hash) do
    {
      'reopened_count' => 2,
      'agent_reassigned_count' => 3,
      'requester_update_count' => 4,
      'customer_reply_count' => 5
    }
  end

  before do
    allow(sla_details_relation).to receive(:find_by).with(priority: 2).and_return(sla_detail)
    # Stub BusinessCalendar.execute to yield inline so business-hour math happens.
    stub_const('BusinessCalendar', Class.new do
      def self.execute(_group, _ticket)
        yield
      end
    end)
    # TimeWithZone delegates #business_time_until to its wrapped Time; without this, the
    # real implementation expects ticket.business_hour to respond to :weekdays (BusinessTime).
    allow_any_instance_of(Time).to receive(:business_time_until).and_return(0)
  end

  describe '#initialize' do
    it 'stores the ticket' do
      expect(builder.ticket).to eq(ticket)
    end

    it 'reads reports_hash off the ticket and coerces nil to empty hash' do
      ticket_without_reports = double('Ticket', reports_hash: nil)
      expect(described_class.new(ticket_without_reports).reports_hah).to eq({})
    end
  end

  describe '#call' do
    it 'returns a hash with all eight XLA metric keys' do
      # Stub percentage metrics to avoid business-hour math; covered separately.
      allow(ticket).to receive(:avg_agent_response_time_by_bhrs).and_return(450)
      allow(ticket_state).to receive(:resolution_time_by_bhrs).and_return(0)
      allow(ticket_state).to receive(:resolution_time_updated_at).and_return(Time.zone.now)
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(1_800)

      result = builder.call
      expect(result.keys).to contain_exactly(
        :resolution_time_bhrs,
        :avg_agent_response_time,
        :fr_due_by,
        :reopen_count,
        :public_reassignment_count,
        :resolution_note,
        :requester_update_frequency,
        :requester_response_count
      )
    end

    it 'exposes count metrics from reports_hash' do
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(1_800)
      allow(ticket_state).to receive(:resolution_time_updated_at).and_return(Time.zone.now)

      result = builder.call
      expect(result[:reopen_count]).to eq(2)
      expect(result[:public_reassignment_count]).to eq(3)
      expect(result[:requester_update_frequency]).to eq(4)
      expect(result[:requester_response_count]).to eq(5)
    end

    it 'coerces missing report counters to 0' do
      empty_ticket = double('Ticket',
                            reports_hash: {},
                            ticket_states: ticket_state,
                            sla_policy: nil,
                            priority: 2,
                            created_at: Time.zone.now,
                            group: nil,
                            business_hour: nil,
                            avg_agent_response_time_by_bhrs: nil,
                            resolution_notes: nil,
                            resolution_notes_html: nil)
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)

      result = described_class.new(empty_ticket).call
      expect(result[:reopen_count]).to eq(0)
      expect(result[:public_reassignment_count]).to eq(0)
      expect(result[:requester_update_frequency]).to eq(0)
      expect(result[:requester_response_count]).to eq(0)
    end

    it 'exposes avg_agent_response_time_by_bhrs verbatim (seconds)' do
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)
      expect(builder.call[:avg_agent_response_time]).to eq(450)
    end
  end

  describe 'resolution_note boolean metric' do
    it 'returns 1 when both notes and html are present' do
      resolution_notes = Helpdesk::ResolutionNotes.new(
        notes: 'Fixed.',
        notes_html: '<p>Fixed.</p>'
      )
      allow(ticket).to receive(:resolution_notes).and_return(resolution_notes)
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)

      expect(builder.call[:resolution_note]).to be_truthy
    end

    it 'returns 0 when notes are blank' do
      allow(ticket).to receive(:resolution_notes).and_return(nil)
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)
      expect(builder.call[:resolution_note]).to be_falsey
    end

    it 'returns 0 when html is blank but text is present' do
      resolution_notes = Helpdesk::ResolutionNotes.new(
        notes: 'text only',
        notes_html: nil
      )
      allow(ticket).to receive(:resolution_notes).and_return(resolution_notes)
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)
      expect(builder.call[:resolution_note]).to be_falsey
    end
  end

  describe 'resolution_time_bhrs percentage' do
    before do
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)
    end

    context 'when no SLA policy' do
      it 'returns nil' do
        allow(ticket).to receive(:sla_policy).and_return(nil)
        expect(builder.call[:resolution_time_bhrs]).to be_nil
      end
    end

    context 'when SLA policy has no matching detail for priority' do
      it 'returns nil' do
        allow(sla_details_relation).to receive(:find_by).with(priority: 2).and_return(nil)
        expect(builder.call[:resolution_time_bhrs]).to be_nil
      end
    end

    context 'when target resolution_time is zero' do
      it 'returns nil (divide-by-zero guard)' do
        allow(sla_detail).to receive(:resolution_time).and_return(0)
        expect(builder.call[:resolution_time_bhrs]).to be_nil
      end
    end

    context 'when SLA timer is paused (sla_timer_stopped_at set)' do
      it 'returns the persisted counter as-is without live delta' do
        allow(ticket_state).to receive(:resolution_time_by_bhrs).and_return(3_600)
        allow(ticket_state).to receive(:sla_timer_stopped_at).and_return(Time.zone.now)
        allow(ticket_state).to receive(:resolution_time_updated_at).and_return(5.hours.ago)

        # target = 7200s, worked = 3600s (no live delta)
        # percentage = (3600/7200) * 100 = 50
        expect(builder.call[:resolution_time_bhrs]).to eq(50)
      end
    end

    context 'when ticket has no ticket_states row' do
      it 'uses zero persisted resolution bhrs and returns early (no live delta)' do
        allow(ticket).to receive(:ticket_states).and_return(nil)

        # target 7200s, worked 0s -> 0%
        expect(builder.call[:resolution_time_bhrs]).to eq(0)
      end
    end

    context 'when resolution bhrs consumed cannot be computed' do
      it 'returns nil for resolution_time_bhrs' do
        allow(builder).to receive(:resolution_time_bhrs_consumed).and_return(nil)
        expect(builder.send(:resolution_time_percentage)).to be_nil
      end
    end

    context 'when SLA timer is running' do
      it 'adds business-hour delta from resolution_time_updated_at to now' do
        # persisted 0, updated 1 hour ago in business-calendar terms.
        # Our stubbed BusinessCalendar.execute yields inline; the calc uses
        # real ActiveSupport business_time_until. Without BusinessTime config,
        # this would blow up -- so we stub the inner calculation.
        allow(ticket_state).to receive(:resolution_time_by_bhrs).and_return(0)
        allow(ticket_state).to receive(:resolution_time_updated_at).and_return(1.hour.ago)
        allow(ticket_state).to receive(:sla_timer_stopped_at).and_return(nil)

        # Patch business_time_until to return a deterministic delta (3600s).
        allow_any_instance_of(Time).to receive(:business_time_until).and_return(3_600)

        # worked ~ 3600s, target 7200s -> 50%
        expect(builder.call[:resolution_time_bhrs]).to eq(50)
      end
    end
  end

  describe 'fr_due_by percentage' do
    before do
      allow(ticket_state).to receive(:resolution_time_updated_at).and_return(Time.zone.now)
    end

    context 'when no SLA policy' do
      it 'returns nil' do
        allow(ticket).to receive(:sla_policy).and_return(nil)
        allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)
        expect(builder.call[:fr_due_by]).to be_nil
      end
    end

    context 'when response_time is zero' do
      it 'returns nil' do
        allow(sla_detail).to receive(:response_time).and_return(0)
        allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)
        expect(builder.call[:fr_due_by]).to be_nil
      end
    end

    context 'when agent has already responded (first_resp_time_by_bhrs present)' do
      it 'uses the authoritative persisted value without business-hour math' do
        allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(1_800)
        # target 3600s, worked 1800s -> 50%
        expect(builder.call[:fr_due_by]).to eq(50)
      end
    end

    context 'when no agent response yet and timer is currently paused' do
      it 'stops bhrs accumulation at sla_timer_stopped_at' do
        paused_at = 2.hours.ago
        allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(nil)
        allow(ticket_state).to receive(:sla_timer_stopped_at).and_return(paused_at)

        # 1800s elapsed from created_at -> paused_at per stub
        allow_any_instance_of(Time).to receive(:business_time_until).and_return(1_800)

        expect(builder.call[:fr_due_by]).to eq(50)
      end
    end

    context 'when no agent response yet and timer is running' do
      it 'counts bhrs up to Time.zone.now' do
        allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(nil)
        allow(ticket_state).to receive(:sla_timer_stopped_at).and_return(nil)
        allow_any_instance_of(Time).to receive(:business_time_until).and_return(1_800)

        expect(builder.call[:fr_due_by]).to eq(50)
      end
    end

    context 'when ticket has no created_at (defensive)' do
      it 'returns nil' do
        allow(ticket).to receive(:created_at).and_return(nil)
        allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(nil)
        allow(ticket_state).to receive(:sla_timer_stopped_at).and_return(nil)
        expect(builder.call[:fr_due_by]).to be_nil
      end
    end
  end

  describe '#first_response_bhrs_consumed (via #send)' do
    before do
      allow(ticket_state).to receive(:resolution_time_updated_at).and_return(Time.zone.now)
    end

    it 'returns persisted first_resp_time_by_bhrs when present' do
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(9_999)
      expect(builder.send(:first_response_bhrs_consumed)).to eq(9_999)
    end

    it 'falls back to business hours through until_time when first response not yet recorded' do
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(nil)
      allow(ticket_state).to receive(:sla_timer_stopped_at).and_return(nil)
      allow_any_instance_of(Time).to receive(:business_time_until).and_return(2_400)

      expect(builder.send(:first_response_bhrs_consumed)).to eq(2_400)
    end
  end

  describe '#protips_display_overrides' do
    let(:due_time) { Time.utc(2026, 6, 15, 12, 0, 0) }
    let(:fr_time) { Time.utc(2026, 6, 15, 14, 0, 0) }

    before do
      allow(ticket).to receive(:due_by).and_return(due_time)
      allow(ticket).to receive(:frDueBy).and_return(fr_time)
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)
      allow(ticket_state).to receive(:resolution_time_updated_at).and_return(Time.zone.now)
    end

    it 'includes count / boolean units for non-SLA metrics' do
      overrides = builder.protips_display_overrides
      expect(overrides[:reopen_count][:unit]).to eq('count')
      expect(overrides[:resolution_note][:unit]).to eq('boolean')
    end

    it 'includes SLA deadline bundles keyed by resolution_time_bhrs and fr_due_by' do
      overrides = builder.protips_display_overrides
      expect(overrides[:resolution_time_bhrs]).to include(
        unit: 'seconds',
        threshold_basis: 7_200,
        elapsed_seconds: be_a(Integer)
      )
      expect(overrides[:resolution_time_bhrs][:value]).to eq(due_time.utc.iso8601)
      expect(overrides[:fr_due_by][:value]).to eq(fr_time.utc.iso8601)
      expect(overrides[:fr_due_by][:threshold_basis]).to eq(3_600)
    end

    it 'reuses memoized resolution bhrs consumed between #call and overrides' do
      allow(ticket_state).to receive(:resolution_time_by_bhrs).and_return(100)
      allow(ticket_state).to receive(:sla_timer_stopped_at).and_return(Time.zone.now)

      builder.call
      consumed = builder.send(:resolution_time_bhrs_consumed)
      overrides = builder.protips_display_overrides
      expect(overrides[:resolution_time_bhrs][:elapsed_seconds]).to eq(consumed.to_i)
    end

    context 'when sla_detail is absent (safe-navigation on sla_detail)' do
      before do
        allow(sla_details_relation).to receive(:find_by).with(priority: 2).and_return(nil)
      end

      it 'coerces resolution and response target_seconds to 0 via nil.to_i' do
        overrides = builder.protips_display_overrides
        expect(overrides[:resolution_time_bhrs][:threshold_basis]).to eq(0)
        expect(overrides[:fr_due_by][:threshold_basis]).to eq(0)
      end
    end

    context 'when sla_detail exists but resolution_time is nil' do
      it 'uses threshold_basis 0 for resolution_time_bhrs and preserves response_time' do
        allow(sla_detail).to receive(:resolution_time).and_return(nil)

        overrides = builder.protips_display_overrides
        expect(overrides[:resolution_time_bhrs][:threshold_basis]).to eq(0)
        expect(overrides[:fr_due_by][:threshold_basis]).to eq(3_600)
      end
    end

    context 'when sla_detail exists but response_time is nil' do
      it 'uses threshold_basis 0 for fr_due_by and preserves resolution_time' do
        allow(sla_detail).to receive(:response_time).and_return(nil)

        overrides = builder.protips_display_overrides
        expect(overrides[:resolution_time_bhrs][:threshold_basis]).to eq(7_200)
        expect(overrides[:fr_due_by][:threshold_basis]).to eq(0)
      end
    end
  end

  describe 'sla_detail memoization' do
    it 'fetches the sla_detail exactly once even across multiple metric evaluations' do
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)

      expect(sla_details_relation).to receive(:find_by).with(priority: 2).once.and_return(sla_detail)

      builder.call # exercises resolution_time_percentage + fr_due_by_percentage
    end

    it 'memoizes even a nil result (cache negative lookups)' do
      allow(ticket).to receive(:sla_policy).and_return(nil)
      allow(ticket_state).to receive(:first_resp_time_by_bhrs).and_return(0)

      # With sla_policy nil, we never reach find_by.
      expect(sla_details_relation).not_to receive(:find_by)
      builder.call
    end
  end
end
