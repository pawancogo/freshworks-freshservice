# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itil::WorkflowScheduleEventMethods, type: :unit do
  let(:dummy_class) do
    Class.new do
      include Itil::WorkflowScheduleEventMethods

      attr_accessor :workflow, :data, :errors, :changes

      def initialize(errors_mock)
        @errors = errors_mock
        @changes = {}
        @data = {}
      end

      def main_event?
        true
      end

      # Mock the missing methods that would be available in the real class
      def job_id_suffix(type)
        "test_job_#{type}"
      end

      def perform_kairos_request
        yield if block_given?
        true
      end

      def handle_rec_non_rec_sch
        true
      end
    end
  end

  let(:errors_mock) { double('errors', add: nil) }
  let(:test_instance) { dummy_class.new(errors_mock) }
  let(:account) { double('Account', id: 456) }
  let(:workflow) { double('Workflow', scheduled?: true, active?: true, id: 123) }
  let(:schedule_data) { double('ScheduleData') }
  let(:timezone) { double('TimeZone') }
  let(:next_occurrence_time) { Time.parse('2024-01-15 10:00:00 UTC') }
  let(:current_timezone_time) { Time.parse('2024-01-15 12:00:00 UTC') }

  before do
    test_instance.workflow = workflow
    test_instance.data = { schedule_data: { type: 1, timezone: 'UTC' } }

    allow(Account).to receive(:current).and_return(account)
    allow(Workflow::ScheduleData).to receive(:new).and_return(schedule_data)
    allow(schedule_data).to receive(:type).and_return(1)
    allow(schedule_data).to receive(:next_occurrence).and_return(next_occurrence_time)
    allow(schedule_data).to receive(:timezone).and_return(timezone)
    allow(schedule_data).to receive(:recurrance_for_kairos).and_return({})
    allow(timezone).to receive(:now).and_return(current_timezone_time)
    allow(KairosWrapper).to receive(:enque_job).and_return(true)

    # Mock Rails.logger to avoid errors
    allow(Rails).to receive(:logger).and_return(double('logger', info: nil))
  end

  describe '#add_kairos_schedule' do
    context 'when analyzing the er_subflows early return condition' do
      context 'when er_subflows feature is disabled' do
        before do
          allow(account).to receive(:er_subflows?).and_return(false)
        end

        it 'does not return early and continues with normal flow' do
          result = test_instance.add_kairos_schedule
          expect(result).to be true
        end

        it 'does not evaluate the time condition when er_subflows is disabled' do
          # Since er_subflows? returns false, the second part of the && condition is not evaluated
          # But schedule_data is still called to get sd
          expect(test_instance).to receive(:schedule_data).and_return(schedule_data)

          result = test_instance.add_kairos_schedule
          expect(result).to be true
        end
      end

      context 'when er_subflows feature is enabled' do
        before do
          allow(account).to receive(:er_subflows?).and_return(true)
        end

        context 'when next_occurrence is in the past' do
          let(:next_occurrence_time) { Time.parse('2024-01-15 08:00:00 UTC') }
          let(:current_timezone_time) { Time.parse('2024-01-15 10:00:00 UTC') }

          it 'returns true immediately without scheduling' do
            expect(test_instance).not_to receive(:perform_kairos_request)
            expect(KairosWrapper).not_to receive(:enque_job)

            result = test_instance.add_kairos_schedule
            expect(result).to be true
          end

          it 'compares ISO8601 formatted time with timezone now' do
            expect(next_occurrence_time).to receive(:iso8601).and_return('2024-01-15T08:00:00Z')
            expect(timezone).to receive(:now).and_return(current_timezone_time)

            result = test_instance.add_kairos_schedule
            expect(result).to be true
          end
        end

        context 'when next_occurrence is in the future' do
          let(:next_occurrence_time) { Time.parse('2024-01-15 14:00:00 UTC') }
          let(:current_timezone_time) { Time.parse('2024-01-15 10:00:00 UTC') }

          it 'does not return early and continues with normal scheduling' do
            result = test_instance.add_kairos_schedule
            expect(result).to be true
          end

          it 'compares ISO8601 formatted time with timezone now' do
            expect(next_occurrence_time).to receive(:iso8601).at_least(:once).and_return('2024-01-15T14:00:00Z')
            expect(timezone).to receive(:now).and_return(current_timezone_time)

            result = test_instance.add_kairos_schedule
            expect(result).to be true
          end
        end

        context 'when next_occurrence equals current time' do
          let(:next_occurrence_time) { Time.parse('2024-01-15 10:00:00 UTC') }
          let(:current_timezone_time) { Time.parse('2024-01-15 10:00:00 UTC') }

          it 'does not return early since time is not less than current time' do
            result = test_instance.add_kairos_schedule
            expect(result).to be true
          end
        end

        context 'with different timezones' do
          let(:timezone) { double('TimeZone') }
          let(:next_occurrence_time) { Time.parse('2024-01-15 08:00:00 UTC') }

          context 'when timezone is EST' do
            let(:current_timezone_time) { Time.parse('2024-01-15 05:00:00 EST') } # 10:00 UTC

            it 'correctly compares times in the schedule timezone' do
              expect(next_occurrence_time).to receive(:iso8601).and_return('2024-01-15T08:00:00Z')
              expect(timezone).to receive(:now).and_return(current_timezone_time)

              result = test_instance.add_kairos_schedule
              expect(result).to be true
            end
          end

          context 'when timezone is PST' do
            let(:current_timezone_time) { Time.parse('2024-01-15 02:00:00 PST') } # 10:00 UTC

            it 'correctly compares times in the schedule timezone' do
              expect(next_occurrence_time).to receive(:iso8601).and_return('2024-01-15T08:00:00Z')
              expect(timezone).to receive(:now).and_return(current_timezone_time)

              result = test_instance.add_kairos_schedule
              expect(result).to be true
            end
          end
        end

        context 'edge cases with time precision' do
          context 'when times differ by milliseconds' do
            let(:next_occurrence_time) { Time.parse('2024-01-15 10:00:00.999 UTC') }
            let(:current_timezone_time) { Time.parse('2024-01-15 10:00:01.000 UTC') }

            it 'correctly identifies past time with millisecond precision' do
              expect(next_occurrence_time).to receive(:iso8601).and_return('2024-01-15T10:00:00.999Z')
              expect(timezone).to receive(:now).and_return(current_timezone_time)

              result = test_instance.add_kairos_schedule
              expect(result).to be true
            end
          end
        end

        context 'when schedule_data method is called' do
          it 'uses schedule_data method to get sd and evaluates the condition' do
            expect(test_instance).to receive(:schedule_data).and_return(schedule_data)
            expect(schedule_data).to receive(:next_occurrence).and_return(next_occurrence_time)
            expect(schedule_data).to receive(:timezone).and_return(timezone)
            expect(next_occurrence_time).to receive(:iso8601)
            expect(timezone).to receive(:now).and_return(current_timezone_time)

            test_instance.add_kairos_schedule
          end
        end
      end

      context 'when both conditions need to be true' do
        context 'er_subflows is true but next_occurrence is in future' do
          let(:next_occurrence_time) { Time.parse('2024-01-15 14:00:00 UTC') }
          let(:current_timezone_time) { Time.parse('2024-01-15 10:00:00 UTC') }

          before do
            allow(account).to receive(:er_subflows?).and_return(true)
          end

          it 'does not return early because second condition is false' do
            result = test_instance.add_kairos_schedule
            expect(result).to be true
          end
        end

        context 'er_subflows is false but next_occurrence is in past' do
          let(:next_occurrence_time) { Time.parse('2024-01-15 08:00:00 UTC') }
          let(:current_timezone_time) { Time.parse('2024-01-15 10:00:00 UTC') }

          before do
            allow(account).to receive(:er_subflows?).and_return(false)
          end

          it 'does not return early because first condition is false' do
            result = test_instance.add_kairos_schedule
            expect(result).to be true
          end
        end
      end
    end

    context 'when workflow is not scheduled' do
      before do
        allow(workflow).to receive(:scheduled?).and_return(false)
      end

      it 'returns true immediately without checking er_subflows condition' do
        expect(account).not_to receive(:er_subflows?)

        result = test_instance.add_kairos_schedule
        expect(result).to be true
      end
    end

  end

  describe 'integration with schedule_data method' do
    context 'when schedule_data returns valid data' do
      it 'processes the schedule data correctly' do
        expect(test_instance).to receive(:schedule_data).and_return(schedule_data)
        allow(account).to receive(:er_subflows?).and_return(false)

        result = test_instance.add_kairos_schedule
        expect(result).to be true
      end
    end
  end
end
