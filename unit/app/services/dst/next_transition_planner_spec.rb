# frozen_string_literal: true

# Unit run may not load ActiveSupport; planner and examples use 6.months.
Integer.class_eval { def months; self * 30 * 24 * 60 * 60; end } unless 1.respond_to?(:months)

require "#{ROOT}/app/services/dst/next_transition_planner"

# Fakes for DST transition objects (defined outside block to satisfy Lint/ConstantDefinitionInBlock)
class FakeTimestamp
  def initialize(epoch)
    @epoch = epoch
  end
  def value = @epoch
  def to_time = Time.at(@epoch).utc
end

class FakeOffset
  def initialize(dst:)
    @dst = dst
  end
  def dst? = @dst
end

class FakeTransition
  attr_reader :at, :offset, :previous_offset
  def initialize(epoch:, before_offset:, after_offset:, before_dst:, after_dst:)
    @at = FakeTimestamp.new(epoch)
    @previous_offset = FakeOffset.new(dst: before_dst)
    @offset = FakeOffset.new(dst: after_dst)
  end
end

RSpec.describe Dst::NextTransitionPlanner, type: :unit do
  def stub_time_current_for_dst_range(now: Time.utc(2026, 1, 1, 12, 0, 0), limit: Time.utc(2027, 1, 1, 12, 0, 0))
    allow(Time).to receive(:current).and_return(now)
    allow(now).to receive(:utc).and_return(now)
    allow(now).to receive(:+).with(anything).and_return(limit)
  end

  before do
    stub_const('Rails', Class.new) unless defined?(Rails)
    allow(Rails).to receive(:logger).and_return(instance_double('Logger', error: nil, tagged: nil))
    stub_const('TaggedLogWriter', Class.new) unless defined?(TaggedLogWriter)
    allow(TaggedLogWriter).to receive(:info)
    allow(TaggedLogWriter).to receive(:error)
    stub_const('ActiveSupport', Module.new) unless defined?(ActiveSupport)
    stub_const('ActiveSupport::TimeZone', Class.new) unless defined?(ActiveSupport::TimeZone)
    stub_const('GlobalSidekiqWorker', Class.new)
    stub_const('Scheduler', Module.new)
    stub_const('Scheduler::KairosScheduler', Class.new)
    stub_const('KairosWrapper', Module.new)
    stub_const('KairosWrapper::LOW_RPM', 'low_rpm')
    allow(GlobalSidekiqWorker).to receive(:enqueue)
  end

  describe '#initialize' do
    it 'sets to_invoke and default lookahead' do
      planner = described_class.new(to_invoke: 'dst_transition_timescore_update')
      expect(planner.to_invoke).to eq('dst_transition_timescore_update')
      expect(planner.lookahead).to eq(described_class::DEFAULT_LOOKAHEAD)
    end

    it 'accepts optional lookahead' do
      planner = described_class.new(to_invoke: 'x', lookahead: 6.months)
      expect(planner.lookahead).to eq(6.months)
    end
  end

  describe '#schedule_all_from_used_timezones' do
    it 'calls schedule_next_for_timezones with all_timezones' do
      planner = described_class.new(to_invoke: 'dst_transition_timescore_update')
      allow(planner).to receive(:all_timezones).and_return(['America/Chicago'])
      allow(planner).to receive(:schedule_next_for_timezones)

      planner.schedule_all_from_used_timezones

      expect(planner).to have_received(:schedule_next_for_timezones).with(['America/Chicago'])
    end
  end

  describe '#schedule_next_for_timezones' do
    it 'enqueues one Kairos job per cohort with correct webhook_params' do
      epoch = Time.utc(2026, 3, 8, 8, 0, 0).to_i
      cohort = described_class::Cohort.new(
        transition_time: FakeTimestamp.new(epoch),
        timezones: ['America/Chicago', 'America/New_York']
      )
      planner = described_class.new(to_invoke: 'dst_transition_timescore_update')
      allow(planner).to receive(:build_cohorts_for).and_return({ "dst:#{epoch}" => cohort })

      planner.schedule_next_for_timezones(['America/Chicago'])

      expect(GlobalSidekiqWorker).to have_received(:enqueue).with(
        Scheduler::KairosScheduler,
        hash_including(
          method: 'enque_job',
          id: "dst:#{epoch}",
          scheduled_time: Time.at(epoch).utc.iso8601,
          job_data: { timezones: 'America/Chicago,America/New_York' },
          webhook_params: {
            to_invoke: 'dst_transition_timescore_update'
          }
        )
      )
    end

    it 'does not enqueue when build_cohorts_for returns empty' do
      planner = described_class.new(to_invoke: 'dst_transition_timescore_update')
      allow(planner).to receive(:build_cohorts_for).and_return({})

      planner.schedule_next_for_timezones(['America/Chicago'])

      expect(GlobalSidekiqWorker).not_to have_received(:enqueue)
    end

    it 'logs schedule completed via TaggedLogWriter with cohort count' do
      epoch = Time.utc(2026, 3, 8, 8, 0, 0).to_i
      cohort = described_class::Cohort.new(
        transition_time: FakeTimestamp.new(epoch),
        timezones: ['America/Chicago']
      )
      planner = described_class.new(to_invoke: 'dst_transition_timescore_update')
      allow(planner).to receive(:build_cohorts_for).and_return({ "dst:#{epoch}" => cohort })

      planner.schedule_next_for_timezones(['America/Chicago'])

      expect(TaggedLogWriter).to have_received(:info).with(
        msg: 'Scheduled DST transition kairos job for 1 DST cohorts',
        tag: 'Dst::NextTransitionPlanner'
      )
    end

    it 'logs and re-raises on error via TaggedLogWriter.error' do
      planner = described_class.new(to_invoke: 'dst_transition_timescore_update')
      allow(planner).to receive(:build_cohorts_for).and_raise(StandardError.new('boom'))

      expect { planner.schedule_next_for_timezones(['America/Chicago']) }.to raise_error(StandardError, 'boom')
      expect(TaggedLogWriter).to have_received(:error).with(
        msg: 'Scheduling failed: boom',
        tag: 'Dst::NextTransitionPlanner'
      )
    end
  end

  describe '#build_cohorts_for' do
    it 'groups timezones by transition epoch and returns cohorts' do
      stub_time_current_for_dst_range
      tz1 = 'America/Chicago'
      tz2 = 'America/New_York'
      epoch = Time.utc(2026, 3, 8, 8, 0, 0).to_i
      transition = FakeTransition.new(
        epoch: epoch,
        before_offset: -21_600,
        after_offset: -18_000,
        before_dst: false,
        after_dst: true
      )
      tzinfo_double = instance_double('TZInfo::Timezone')
      allow(tzinfo_double).to receive(:transitions_up_to).and_return([transition])
      zone = instance_double('ActiveSupport::TimeZone', tzinfo: tzinfo_double)
      allow(ActiveSupport::TimeZone).to receive(:[]).with(tz1).and_return(zone)
      allow(ActiveSupport::TimeZone).to receive(:[]).with(tz2).and_return(zone)

      planner = described_class.new(to_invoke: 'dst_transition_timescore_update')
      cohorts = planner.send(:build_cohorts_for, [tz1, tz2])

      expect(cohorts.size).to eq(1)
      key, cohort = cohorts.first
      expect(key).to eq("dst:#{epoch}")
      expect(cohort.timezones).to match_array([tz1, tz2])
      expect(cohort.transition_time.value).to eq(epoch)
    end
  end

  describe '#cohort_key' do
    it 'returns dst:epoch' do
      planner = described_class.new(to_invoke: 'dst_transition_timescore_update')
      expect(planner.send(:cohort_key, 1_775_043_600)).to eq('dst:1775043600')
    end
  end

  describe '#all_timezones' do
    it 'returns timezone names from ActiveSupport::TimeZone.all' do
      zones = [
        instance_double('ActiveSupport::TimeZone', name: 'America/Chicago'),
        instance_double('ActiveSupport::TimeZone', name: 'UTC')
      ]
      allow(ActiveSupport::TimeZone).to receive(:all).and_return(zones)
      planner = described_class.new(to_invoke: 'dst_transition_timescore_update')
      expect(planner.send(:all_timezones)).to match_array(%w[America/Chicago UTC])
    end
  end
end
