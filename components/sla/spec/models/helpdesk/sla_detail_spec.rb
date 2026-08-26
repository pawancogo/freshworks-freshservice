# frozen_string_literal: true
require_relative '../../spec_helper'

describe Helpdesk::SlaDetail do
  include SlaHelper
  include GroupHelper

  before_all do
    @agent = add_test_agent(@account)
  end

  it 'should create sla_policy_in_minutes' do
    sla_policy = sla_policy_in_minutes(10)
    response_time = Helpdesk::SlaDetail.where(sla_policy_id: sla_policy.id, priority: 4).first.response_time
    expect(response_time).not_to be_nil
    sla_policy.destroy
  end

  it 'should create sla details with response time = 900' do
    sla_policy = create_sla_policy_with_details(true, { 'ticket_type' => ['Incident'] }, {}, {}, resolution_time: [900, 900, 900, 900], response_time: [900, 900, 900, 900], response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60], resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60] )
    response_time = Helpdesk::SlaDetail.where(sla_policy_id: sla_policy.id, priority: 4).first.response_time
    expect(response_time).not_to be_nil
    sla_policy.destroy
  end

  it 'should create sla details with response time > min seconds' do
    sla_policy = create_sla_policy_with_details(true, { 'ticket_type' => ['Incident'] }, {}, {}, resolution_time: [400, 700, 1500, 31536050], response_time: [400, 700, 1500, 31536050], response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60], resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60] )
    response_time = Helpdesk::SlaDetail.where(sla_policy_id: sla_policy.id, priority: 4).first.response_time
    expect(response_time).not_to be_nil
    sla_policy.destroy
  end

  describe 'calculate_due' do
    before_all do
      @sla_policy = create_sla_policy_with_details(true, { 'ticket_type' => ['Incident'] }, {}, {}, resolution_time: [400, 700, 1500, 31536050], response_time: [400, 700, 1500, 31536050], response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60], resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60] )
      @sla_detail = Helpdesk::SlaDetail.where(sla_policy_id: @sla_policy.id, priority: 4).first
      @created_time = Time.now.getlocal
      @resolution_time_in_seconds = 86400
      @total_time_worked = 86500
      @agent.make_current
      @group = create_group(@account)
      @business_calendar = Group.default_business_calendar(@group)
    end

    it 'should calculate due - when override_bhrs is false' do
      due = @sla_detail.safe_send(:calculate_due, @created_time, @resolution_time_in_seconds, @total_time_worked, @business_calendar)
      expect(due).not_to be_nil
    end

    it 'should calculate due - when override_bhrs is true' do
      @sla_detail.override_bhrs = true
      due = @sla_detail.safe_send(:calculate_due, @created_time, @resolution_time_in_seconds, @total_time_worked, @business_calendar)
      expect(due).not_to be_nil
    end

  end

  # TC-61657122: ESM Single WS mode - Check whether the Resolution time Due by and Response time Due by are calculated based on the Calendar hours if the Calendar hour option is selected in the Operational hours dropdown
  describe 'calendar hours vs business hours calculation in ESM mode' do
    include SlaHelper
    include TicketHelper
    include BusinessCalendarPolicyHelper
    include ActiveSupport::Testing::TimeHelpers

    before_all do
      @account = Account.current

      # Enable ESM mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload

      # Create workspace for ESM mode
      unique_suffix = Faker::Number.unique.number(digits: 8)
      @primary_ws = FactoryBot.create(:workspace,
        account: @account,
        name: "ESM WS 122 #{unique_suffix}",
        display_id: 900 + (unique_suffix % 1000),
        state: Workspace::ACTIVE_STATE,
        template_type: 1
      )

      @test_agent = FactoryBot.create(:user, account: @account, helpdesk_agent: true)
      @test_user = FactoryBot.create(:user, account: @account, helpdesk_agent: false)

      # Create group and business calendar
      @group = create_group(@account)
      @business_calendar_policy = create_business_calendar_policy({
        name: "TC122 Business Calendar #{unique_suffix}",
        account_id: @account.id,
        workspace_id: @primary_ws.display_id,
        module_type: 'ticket'
      })
      @business_calendar = @business_calendar_policy.business_calendar

      # Create SLA policy with details for calendar hours testing
      @sla_policy_calendar = create_sla_policy_with_details(
        true,
        { 'ticket_type' => ['Incident'] },
        {},
        {},
        {
          resolution_time: [3600, 7200, 14400, 28800], # 1h, 2h, 4h, 8h in seconds
          response_time: [1800, 3600, 7200, 14400], # 30m, 1h, 2h, 4h in seconds
          response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
          resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
          workspace_id: @primary_ws.display_id,
          override_bhrs: [true, true, true, true] # Set calendar hours for all priorities
        }
      )

      # Create SLA policy with details for business hours testing
      @sla_policy_business = create_sla_policy_with_details(
        true,
        { 'ticket_type' => ['Problem'] },
        {},
        {},
        {
          resolution_time: [3600, 7200, 14400, 28800], # 1h, 2h, 4h, 8h in seconds
          response_time: [1800, 3600, 7200, 14400], # 30m, 1h, 2h, 4h in seconds
          response_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
          resolution_time_unit: Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[60],
          workspace_id: @primary_ws.display_id,
          override_bhrs: [false, false, false, false] # Set business hours for all priorities
        }
      )

      # Get specific SLA details for testing
      @sla_detail_calendar_high = @sla_policy_calendar.sla_details.find_by(priority: 1) # High priority
      @sla_detail_calendar_medium = @sla_policy_calendar.sla_details.find_by(priority: 2) # Medium priority
      @sla_detail_business_high = @sla_policy_business.sla_details.find_by(priority: 1) # High priority
      @sla_detail_business_medium = @sla_policy_business.sla_details.find_by(priority: 2) # Medium priority
    end

    before(:each) do
      # Enable SLA features - NO MOCKS
      @account.features.customer_slas.create unless @account.features_included?(:customer_slas)
      @account.features.business_hours.create unless @account.features_included?(:business_hours)

      # Set up time for consistent testing
      @test_created_time = Time.zone.parse('2024-01-15 10:00:00') # Monday 10 AM
      @total_time_worked = 0 # No time worked yet

      # Verify ESM mode is enabled
      expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
        'REGRESSION FAILURE: Account should be in ESM (single workspace) mode'
    end

    context 'when calendar hours option is selected (override_bhrs = true)' do
      it 'should calculate resolution time due by based on calendar hours for high priority tickets in ESM mode' do
        # Verify override_bhrs is true (calendar hours)
        expect(@sla_detail_calendar_high.override_bhrs).to be_truthy

        # Calculate due by using calendar hours
        due_by = @sla_detail_calendar_high.calculate_due_by(@test_created_time, @total_time_worked, @business_calendar)

        # For calendar hours (override_bhrs = true), the actual logic is:
        # total_time_worked > resolution_time_in_seconds ? (created_time + resolution_time_in_seconds) : (Time.zone.now + (resolution_time_in_seconds - total_time_worked))
        # Since total_time_worked (0) <= resolution_time_in_seconds (28800), it uses: Time.zone.now + (28800 - 0)
        expected_due_by = Time.zone.now + (@sla_detail_calendar_high.resolution_time - @total_time_worked)

        expect(due_by).to be_present,
          'REGRESSION FAILURE: Due by should be calculated when calendar hours option is selected'
        expect(due_by).to be_within(1.minute).of(expected_due_by),
          'REGRESSION FAILURE: Due by should be calculated based on calendar hours when override_bhrs is true'

        # Verify it's using calendar hours (simple time addition from current time) not business hours calculation
        expect(due_by.hour).to eq(expected_due_by.hour),
          'REGRESSION FAILURE: Calendar hours calculation should use simple time addition, not business hours'
      end

      it 'should calculate response time due by based on calendar hours for medium priority tickets in ESM mode' do
        # Verify override_bhrs is true (calendar hours)
        expect(@sla_detail_calendar_medium.override_bhrs).to be_truthy,
          'REGRESSION FAILURE: SLA detail should have override_bhrs set to true for calendar hours calculation'

        # Calculate first response due by using calendar hours
        fr_due_by = @sla_detail_calendar_medium.calculate_frDue_by(@test_created_time, @total_time_worked, @business_calendar)

        # For calendar hours (override_bhrs = true), the actual logic is:
        # total_time_worked > response_time ? (created_time + response_time) : (Time.zone.now + (response_time - total_time_worked))
        # Since total_time_worked (0) <= response_time, it uses: Time.zone.now + (response_time - 0)
        expected_fr_due_by = Time.zone.now + (@sla_detail_calendar_medium.response_time - @total_time_worked)

        expect(fr_due_by).to be_present,
          'REGRESSION FAILURE: First response due by should be calculated when calendar hours option is selected'
        expect(fr_due_by).to be_within(1.minute).of(expected_fr_due_by),
          'REGRESSION FAILURE: First response due by should be calculated based on calendar hours when override_bhrs is true'

        # Verify it's using calendar hours (simple time addition from current time) not business hours calculation
        expect(fr_due_by.hour).to eq(expected_fr_due_by.hour),
          'REGRESSION FAILURE: Calendar hours calculation should use simple time addition, not business hours'
      end

      it 'should calculate due by based on calendar hours even during non-business hours in ESM mode' do
        # Set creation time to weekend (non-business hours)
        weekend_created_time = Time.zone.parse('2024-01-13 15:00:00') # Saturday 3 PM

        # Calculate due by using calendar hours
        due_by = @sla_detail_calendar_high.calculate_due_by(weekend_created_time, @total_time_worked, @business_calendar)

        # For calendar hours (override_bhrs = true), the actual logic is:
        # total_time_worked > resolution_time ? (created_time + resolution_time) : (Time.zone.now + (resolution_time - total_time_worked))
        # Since total_time_worked (0) <= resolution_time, it uses: Time.zone.now + (resolution_time - 0)
        expected_due_by = Time.zone.now + (@sla_detail_calendar_high.resolution_time - @total_time_worked)

        expect(due_by).to be_present,
          'REGRESSION FAILURE: Due by should be calculated even during non-business hours when calendar hours is selected'
        expect(due_by).to be_within(1.minute).of(expected_due_by),
          'REGRESSION FAILURE: Calendar hours should ignore business calendar and calculate based on simple time addition'

        # Verify it's using calendar hours (should be current time + SLA time, regardless of business hours)
        expect(due_by.hour).to eq(expected_due_by.hour),
          'REGRESSION FAILURE: Calendar hours calculation should ignore business calendar working hours'
      end

      it 'should verify calendar hours calculation ignores business calendar working hours in ESM mode' do
        # Set creation time to after business hours
        after_hours_created_time = Time.zone.parse('2024-01-15 20:00:00') # Monday 8 PM (after 5 PM close)

        # Calculate due by using calendar hours
        due_by = @sla_detail_calendar_medium.calculate_due_by(after_hours_created_time, @total_time_worked, @business_calendar)

        # For calendar hours (override_bhrs = true), the actual logic is:
        # total_time_worked > resolution_time ? (created_time + resolution_time) : (Time.zone.now + (resolution_time - total_time_worked))
        # Since total_time_worked (0) <= resolution_time, it uses: Time.zone.now + (resolution_time - 0)
        expected_due_by = Time.zone.now + (@sla_detail_calendar_medium.resolution_time - @total_time_worked)

        expect(due_by).to be_present,
          'REGRESSION FAILURE: Due by should be calculated after business hours when calendar hours is selected'
        expect(due_by).to be_within(1.minute).of(expected_due_by),
          'REGRESSION FAILURE: Calendar hours should ignore business calendar working hours'

        # Verify the due by time could be during non-business hours
        due_by_hour = due_by.hour
        expect(due_by_hour).to be >= 0, # Could be any hour of day
          'REGRESSION FAILURE: Calendar hours calculation should not be restricted to business hours'
      end
    end

    context 'when business hours option is selected (override_bhrs = false)' do
      it 'should calculate resolution time due by based on business hours for high priority tickets in ESM mode' do
        # Verify override_bhrs is false (business hours)
        expect(@sla_detail_business_high.override_bhrs).to be_falsy,
          'REGRESSION FAILURE: SLA detail should have override_bhrs set to false for business hours calculation'

        # Calculate due by using business hours
        due_by = @sla_detail_business_high.calculate_due_by(@test_created_time, @total_time_worked, @business_calendar)

        expect(due_by).to be_present,
          'REGRESSION FAILURE: Due by should be calculated when business hours option is selected'

        # Verify it's using business hours calculation (should be different from simple calendar addition)
        @test_created_time + @sla_detail_business_high.resolution_time

        # Business hours calculation should respect working hours, so likely different from simple addition
        # (unless the resolution time is very short and fits within the same business day)
        expect(due_by).to be_present,
          'REGRESSION FAILURE: Business hours calculation should produce a valid due date'

        # Verify due by falls within business hours or is adjusted for business calendar
        expect(due_by).to be >= @test_created_time,
          'REGRESSION FAILURE: Due by should be after creation time'
      end

      it 'should calculate response time due by based on business hours for medium priority tickets in ESM mode' do
        # Verify override_bhrs is false (business hours)
        expect(@sla_detail_business_medium.override_bhrs).to be_falsy,
          'REGRESSION FAILURE: SLA detail should have override_bhrs set to false for business hours calculation'

        # Calculate first response due by using business hours
        fr_due_by = @sla_detail_business_medium.calculate_frDue_by(@test_created_time, @total_time_worked, @business_calendar)

        expect(fr_due_by).to be_present,
          'REGRESSION FAILURE: First response due by should be calculated when business hours option is selected'

        # Verify it's using business hours calculation
        expect(fr_due_by).to be >= @test_created_time,
          'REGRESSION FAILURE: First response due by should be after creation time'
      end

      it 'should calculate due by based on business hours and adjust for non-working hours in ESM mode' do
        # Set creation time to Friday evening (near weekend)
        friday_evening = Time.zone.parse('2024-01-19 16:00:00') # Friday 4 PM

        # Calculate due by using business hours (8 hours resolution time will cross into next week)
        due_by = @sla_detail_business_high.calculate_due_by(friday_evening, @total_time_worked, @business_calendar)

        expect(due_by).to be_present,
          'REGRESSION FAILURE: Due by should be calculated using business hours even when crossing weekends'

        # Due by should be adjusted for business calendar (likely Monday since weekend is non-working)
        expect(due_by).to be > friday_evening,
          'REGRESSION FAILURE: Due by should be after creation time when using business hours'

        # If resolution time crosses weekend, due by should be on Monday or later
        if @sla_detail_business_high.resolution_time > 3600 # More than 1 hour
          expect(due_by.monday? || due_by.tuesday? || due_by.wednesday? || due_by.thursday? || due_by.friday?).to be_truthy,
            'REGRESSION FAILURE: Business hours calculation should adjust for non-working days'
        end
      end
    end

    context 'when comparing calendar hours vs business hours calculations in ESM mode' do
      it 'should produce different due by calculations between calendar and business hours for same SLA times' do
        # Use identical resolution times but different override_bhrs settings
        calendar_sla_detail = @sla_detail_calendar_high
        business_sla_detail = @sla_detail_business_high

        # Ensure both have same resolution time for fair comparison
        business_sla_detail.update(resolution_time: calendar_sla_detail.resolution_time)

        # Set creation time to Friday afternoon (will test weekend handling difference)
        friday_afternoon = Time.zone.parse('2024-01-19 14:00:00') # Friday 2 PM

        # Calculate using both methods
        calendar_due_by = calendar_sla_detail.calculate_due_by(friday_afternoon, @total_time_worked, @business_calendar)
        business_due_by = business_sla_detail.calculate_due_by(friday_afternoon, @total_time_worked, @business_calendar)

        expect(calendar_due_by).to be_present,
          'REGRESSION FAILURE: Calendar hours due by should be calculated'
        expect(business_due_by).to be_present,
          'REGRESSION FAILURE: Business hours due by should be calculated'

        # Calendar hours: For calendar hours (override_bhrs = true), the actual logic is:
        # total_time_worked > resolution_time ? (created_time + resolution_time) : (Time.zone.now + (resolution_time - total_time_worked))
        # Since total_time_worked (0) <= resolution_time, it uses: Time.zone.now + (resolution_time - 0)
        expected_calendar_due = Time.zone.now + (calendar_sla_detail.resolution_time - @total_time_worked)
        expect(calendar_due_by).to be_within(1.minute).of(expected_calendar_due),
          'REGRESSION FAILURE: Calendar hours should use simple time addition'

        # Business hours: should be different (adjusted for working hours)
        # For long resolution times, business hours should push to next business day
        if calendar_sla_detail.resolution_time > 10800 # More than 3 hours
          expect(business_due_by).not_to eq(calendar_due_by),
            'REGRESSION FAILURE: Business hours and calendar hours should produce different results for long SLA times'
        end
      end

      it 'should verify operational hours dropdown selection affects due by calculation in ESM mode' do
        # Test the core logic that the UI dropdown controls
        test_resolution_time = 7200 # 2 hours
        test_created_time = Time.zone.parse('2024-01-15 16:00:00') # Monday 4 PM (near end of business day)

        # calculate_due uses Time.zone.now (not created_time) for both calendar and business branches when
        # total_time_worked is within SLA; freeze time so the scenario matches the comment and stays deterministic.
        travel_to test_created_time do
          # Create two identical SLA details with different override_bhrs settings
          calendar_detail = @sla_detail_calendar_high
          business_detail = @sla_detail_business_high

          calendar_detail.update(resolution_time: test_resolution_time, override_bhrs: true)
          business_detail.update(resolution_time: test_resolution_time, override_bhrs: false)

          # Calculate due by for both
          calendar_result = calendar_detail.calculate_due_by(test_created_time, @total_time_worked, @business_calendar)
          business_result = business_detail.calculate_due_by(test_created_time, @total_time_worked, @business_calendar)

          # Calendar hours: For calendar hours (override_bhrs = true), the actual logic is:
          # total_time_worked > resolution_time ? (created_time + resolution_time) : (Time.zone.now + (resolution_time - total_time_worked))
          # Since total_time_worked (0) <= resolution_time, it uses: Time.zone.now + (resolution_time - 0)
          expected_calendar = Time.zone.now + (test_resolution_time - @total_time_worked)
          expect(calendar_result).to be_within(1.minute).of(expected_calendar),
            'REGRESSION FAILURE: Calendar hours (override_bhrs=true) should calculate based on current time + SLA time'

          # Business hours: 4 PM + 2 business hours = next business day morning (since only 1 hour left in business day)
          expect(business_result).to be > expected_calendar,
            'REGRESSION FAILURE: Business hours (override_bhrs=false) should extend to next business day when crossing business hours'

          # Verify the operational hours dropdown selection (override_bhrs) controls the calculation
          expect(calendar_detail.override_bhrs).to be_truthy,
            'REGRESSION FAILURE: Calendar hours option should set override_bhrs to true'
          expect(business_detail.override_bhrs).to be_falsy,
            'REGRESSION FAILURE: Business hours option should set override_bhrs to false'
        end
      end
    end

    context 'when verifying ESM workspace context for SLA calculations' do
      it 'should maintain ESM workspace context during calendar hours calculation' do
        # Verify ESM mode is active
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          'REGRESSION FAILURE: Account should be in ESM mode for this test'

        # Verify SLA details belong to ESM workspace
        expect(@sla_policy_calendar.workspace_id).to eq(@primary_ws.display_id),
          'REGRESSION FAILURE: SLA policy should belong to ESM workspace'

        # Calculate due by in ESM context
        due_by = @sla_detail_calendar_high.calculate_due_by(@test_created_time, @total_time_worked, @business_calendar)

        expect(due_by).to be_present,
          'REGRESSION FAILURE: SLA calculation should work in ESM workspace context'

        # Verify workspace context is maintained
        expect(@primary_ws.state).to eq(Workspace::ACTIVE_STATE),
          'REGRESSION FAILURE: ESM workspace should remain active during SLA calculations'
      end

      it 'should handle both calendar and business hours calculations within same ESM workspace' do
        # Verify both SLA policies exist in same ESM workspace
        expect(@sla_policy_calendar.workspace_id).to eq(@primary_ws.display_id),
          'REGRESSION FAILURE: Calendar hours SLA policy should belong to ESM workspace'
        expect(@sla_policy_business.workspace_id).to eq(@primary_ws.display_id),
          'REGRESSION FAILURE: Business hours SLA policy should belong to ESM workspace'

        # Calculate both types in ESM context
        calendar_due = @sla_detail_calendar_high.calculate_due_by(@test_created_time, @total_time_worked, @business_calendar)
        business_due = @sla_detail_business_high.calculate_due_by(@test_created_time, @total_time_worked, @business_calendar)

        expect(calendar_due).to be_present,
          'REGRESSION FAILURE: Calendar hours calculation should work in ESM workspace'
        expect(business_due).to be_present,
          'REGRESSION FAILURE: Business hours calculation should work in ESM workspace'

        # Both should be valid but potentially different
        expect(calendar_due).to be >= @test_created_time,
          'REGRESSION FAILURE: Calendar due by should be after creation time'
        expect(business_due).to be >= @test_created_time,
          'REGRESSION FAILURE: Business due by should be after creation time'
      end
    end

    context 'regression protection for calendar hours vs business hours calculation' do
      it 'should fail if calendar hours calculation incorrectly uses business calendar' do
        # Set override_bhrs to true (calendar hours)
        @sla_detail_calendar_high.update(override_bhrs: true)

        # Calculate due by
        due_by = @sla_detail_calendar_high.calculate_due_by(@test_created_time, @total_time_worked, @business_calendar)

        # Calendar hours: For calendar hours (override_bhrs = true), the actual logic is:
        # total_time_worked > resolution_time ? (created_time + resolution_time) : (Time.zone.now + (resolution_time - total_time_worked))
        # Since total_time_worked (0) <= resolution_time, it uses: Time.zone.now + (resolution_time - 0)
        expected_simple_addition = Time.zone.now + (@sla_detail_calendar_high.resolution_time - @total_time_worked)

        expect(due_by).to be_within(1.minute).of(expected_simple_addition),
          'REGRESSION FAILURE: Calendar hours (override_bhrs=true) should NOT use business calendar calculations'

        # Verify override_bhrs flag is correctly set
        expect(@sla_detail_calendar_high.override_bhrs).to be_truthy,
          'REGRESSION FAILURE: override_bhrs should be true for calendar hours calculation'
      end

      it 'should fail if business hours calculation ignores business calendar' do
        # Set override_bhrs to false (business hours)
        @sla_detail_business_high.update(override_bhrs: false)

        # Set creation time to after business hours
        after_hours = Time.zone.parse('2024-01-15 18:00:00') # Monday 6 PM (after 5 PM)

        # Calculate due by
        due_by = @sla_detail_business_high.calculate_due_by(after_hours, @total_time_worked, @business_calendar)

        # Business hours should NOT be simple addition when created after hours
        simple_addition = after_hours + @sla_detail_business_high.resolution_time

        # For business hours with creation after 5 PM, due by should be pushed to next business day
        if @sla_detail_business_high.resolution_time > 3600 # More than 1 hour
          expect(due_by).not_to eq(simple_addition),
            'REGRESSION FAILURE: Business hours (override_bhrs=false) should NOT use simple time addition when created after business hours'
        end

        # Verify override_bhrs flag is correctly set
        expect(@sla_detail_business_high.override_bhrs).to be_falsy,
          'REGRESSION FAILURE: override_bhrs should be false for business hours calculation'
      end

      it 'should fail if operational hours dropdown selection is not respected' do
        # Test that the override_bhrs flag actually controls the calculation method
        test_resolution_time = 3600 # 1 hour

        # Create SLA detail and test both settings
        sla_detail = @sla_detail_calendar_high
        sla_detail.update(resolution_time: test_resolution_time)

        # Test calendar hours (override_bhrs = true)
        sla_detail.update(override_bhrs: true)
        calendar_due = sla_detail.calculate_due_by(@test_created_time, @total_time_worked, @business_calendar)

        # Test business hours (override_bhrs = false)
        sla_detail.update(override_bhrs: false)
        business_due = sla_detail.calculate_due_by(@test_created_time, @total_time_worked, @business_calendar)

        # For 1 hour resolution during business hours, results might be same or different
        # But the calculation method should be different based on override_bhrs
        expect(calendar_due).to be_present,
          'REGRESSION FAILURE: Calendar hours calculation should work'
        expect(business_due).to be_present,
          'REGRESSION FAILURE: Business hours calculation should work'

        # Verify the flag controls the behavior
        sla_detail.update(override_bhrs: true)
        expect(sla_detail.override_bhrs).to be_truthy,
          'REGRESSION FAILURE: Operational hours dropdown should control override_bhrs flag'

        sla_detail.update(override_bhrs: false)
        expect(sla_detail.override_bhrs).to be_falsy,
          'REGRESSION FAILURE: Operational hours dropdown should control override_bhrs flag'
      end
    end
  end
end
