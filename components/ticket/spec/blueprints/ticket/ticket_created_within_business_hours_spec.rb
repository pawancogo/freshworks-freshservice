# frozen_string_literal: true

require_relative '../../spec_helper'

describe 'created_within_business_hours', type: :unit do
  include TicketHelper
  include GroupHelper
  include BusinessCalendarsHelper
  include AttachmentHelper

  before_all do
    @pst_calendar = create_business_calendar(
      name: "PST BH Test #{Time.now.to_i}",
      time_zone: 'Pacific Time (US & Canada)',
      working_hours: {
        1 => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
        2 => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
        3 => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
        4 => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' },
        5 => { beginning_of_workday: '8:00 am', end_of_workday: '5:00 pm' }
      },
      holiday_data: []
    )
    @pst_calendar.update_column(:deleted, false) if @pst_calendar.deleted.nil?
    @pst_group = create_group(@account, name: "BH Spec Group #{Time.now.to_i}", business_calendar_id: @pst_calendar.id)
  end

  describe 'BusinessHoursCalculation#action_occured_in_bhrs?' do
    let(:dummy_class) { Class.new { include BusinessHoursCalculation } }
    let(:calculator) { dummy_class.new }

    context 'when UTC timestamp crosses midnight but is within PST business hours' do
      let(:utc_action_time) { Time.utc(2026, 2, 19, 0, 5, 0).in_time_zone('UTC') }

      it 'returns true when Time.zone is set to the calendar timezone' do
        Time.use_zone('Pacific Time (US & Canada)') do
          result = calculator.action_occured_in_bhrs?(utc_action_time, @pst_group)
          expect(result).to be true
        end
      end
    end

    context 'when UTC timestamp has NOT crossed midnight and is within PST business hours' do
      let(:utc_action_time) { Time.utc(2026, 2, 18, 23, 58, 0).in_time_zone('UTC') }

      it 'returns true when Time.zone is set to the calendar timezone' do
        Time.use_zone('Pacific Time (US & Canada)') do
          result = calculator.action_occured_in_bhrs?(utc_action_time, @pst_group)
          expect(result).to be true
        end
      end
    end

    context 'when time is outside business hours (after)' do
      let(:utc_action_time) { Time.utc(2026, 2, 19, 2, 0, 0).in_time_zone('UTC') }

      it 'returns false' do
        Time.use_zone('Pacific Time (US & Canada)') do
          result = calculator.action_occured_in_bhrs?(utc_action_time, @pst_group)
          expect(result).to be false
        end
      end
    end

    context 'when time is before business hours' do
      let(:utc_action_time) { Time.utc(2026, 2, 18, 15, 0, 0).in_time_zone('UTC') }

      it 'returns false' do
        Time.use_zone('Pacific Time (US & Canada)') do
          result = calculator.action_occured_in_bhrs?(utc_action_time, @pst_group)
          expect(result).to be false
        end
      end
    end

    context 'with positive UTC offset timezone (IST, UTC+5:30)' do
      before_all do
        @ist_calendar = create_business_calendar(
          time_zone: 'Chennai',
          working_hours: {
            1 => { beginning_of_workday: '9:00 am', end_of_workday: '6:00 pm' },
            2 => { beginning_of_workday: '9:00 am', end_of_workday: '6:00 pm' },
            3 => { beginning_of_workday: '9:00 am', end_of_workday: '6:00 pm' },
            4 => { beginning_of_workday: '9:00 am', end_of_workday: '6:00 pm' },
            5 => { beginning_of_workday: '9:00 am', end_of_workday: '6:00 pm' }
          }
        )
        @ist_calendar.update_column(:deleted, false) if @ist_calendar.deleted.nil?
        @ist_group = create_group(@account, business_calendar_id: @ist_calendar.id)
      end

      it 'correctly evaluates when UTC date is behind local IST date' do
        utc_action_time = Time.utc(2026, 2, 18, 19, 0, 0).in_time_zone('UTC')
        Time.use_zone('Chennai') do
          result = calculator.action_occured_in_bhrs?(utc_action_time, @ist_group)
          expect(result).to be false
        end
      end
    end
  end

  describe 'Blueprint helper created_within_business_hours?' do
    include ::Ticket::BlueprintHelpers::Ticket

    before do
      allow(Group).to receive(:default_business_calendar).and_wrap_original do |method, caller|
        caller&.business_calendar || method.call(caller)
      end
    end

    def build_ticket_with_utc_timestamp(utc_time)
      stub_attachment_virus_check
      ticket = create_ticket
      ticket.update_columns(created_at: utc_time, group_id: @pst_group.id)
      ticket.reload
      ticket
    end

    context 'UTC date rollover (4:05 PM PST = 12:05 AM UTC next day)' do
      it 'returns true for time within business hours despite UTC date crossing midnight' do
        ticket = build_ticket_with_utc_timestamp(Time.utc(2026, 2, 19, 0, 5, 0))
        expect(created_within_business_hours?(ticket)).to be true
      end
    end

    context 'no UTC rollover (3:58 PM PST = 11:58 PM UTC same day)' do
      it 'returns true for time within business hours' do
        ticket = build_ticket_with_utc_timestamp(Time.utc(2026, 2, 18, 23, 58, 0))
        expect(created_within_business_hours?(ticket)).to be true
      end
    end

    context 'after business hours (6:00 PM PST = 2:00 AM UTC next day)' do
      it 'returns false' do
        ticket = build_ticket_with_utc_timestamp(Time.utc(2026, 2, 19, 2, 0, 0))
        expect(created_within_business_hours?(ticket)).to be false
      end
    end

    context 'before business hours (7:00 AM PST = 3:00 PM UTC same day)' do
      it 'returns false' do
        ticket = build_ticket_with_utc_timestamp(Time.utc(2026, 2, 18, 15, 0, 0))
        expect(created_within_business_hours?(ticket)).to be false
      end
    end

    context 'Time.zone restoration' do
      it 'does not leak the business calendar timezone' do
        original_zone = Time.zone
        ticket = build_ticket_with_utc_timestamp(Time.utc(2026, 2, 19, 0, 5, 0))
        created_within_business_hours?(ticket)
        expect(Time.zone).to eq(original_zone)
      end
    end
  end
end
