# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/business_calendar_helper.rb'

describe AuditLog::Transformers::BusinessCalendar do
  let(:klass) { AuditLog::Transformers::BusinessCalendar }

  before_all do
    @account.time_format = '24h'
    @account.save!
  end

  describe '#BusinessCalendar create case' do
    it 'humanizes the create of a business calendar' do
      hypertrail_response = make_business_hour_hypertrail_response_create
      expected_response = make_create_transformer_change
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expect(transformed).to eq(expected_response)
    end
  end

  describe '#BusinessCalendar update case' do
    it 'humanizes the update of working day' do
      hypertrail_response = make_hypertrail_response_of_days_modification
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_update_transformer_change_working_day_update
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of service desk hours to 24x7' do
      hypertrail_response = make_hypertrail_response_for_desk_hours_update
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_update_transformer_change_desk_hours_update
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of 24x7 hours to working hours' do
      hypertrail_response = make_hypertrail_response_for_update_working_hours
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_update_transformer_change_working_hours
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of removing a working a day' do
      hypertrail_response = make_hypertrail_response_remove_working_day
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_update_transformer_change_remove_working_day
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of adding a holiday' do
      hypertrail_response = make_hypertrail_response_add_holiday
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_update_transformer_add_holiday
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of removing holidays' do
      hypertrail_response = make_hypertrail_response_removing_holidays
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_update_transformer_removing_holidays
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of changing names' do
      hypertrail_response = make_hypertrail_response_for_name
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_transformer_update_for_name
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of setting time zones' do
      hypertrail_response = make_hypertrail_response_set_time_zone
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_transformer_response_for_setting_time_zone
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of changing time zones' do
      hypertrail_response = make_hypertrail_response_time_zone_update
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_transformer_response_for_time_zone
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of setting description' do
      hypertrail_response = make_hypertrail_response_for_description
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_transformer_response_for_description
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of modifying description' do
      hypertrail_response = make_hypertrail_response_for_updating_description
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_transformer_response_for_updating_description
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of adding a working day' do
      hypertrail_response = make_hypertrail_response_for_adding_working_day
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_transformer_response_for_adding_working_day
      expect(transformed).to eq(expected_response)
    end

    it 'humanizes the update of timezone if old value is nil' do
      hypertrail_response = make_hypertrail_response_for_updating_nil_time_zone
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_response = make_transformer_response_for_updating_nil_time_zone
      expect(transformed).to eq(expected_response)
    end
  end

  describe '#BusinessCalendar destroy case' do
    it 'humanizes the destroy of a business hour' do
      hypertrail_response = make_hypertrail_response_destroying_business_hour
      transformed = klass.new(hypertrail_response, {}).transform[:changes]
      expected_output = make_destroy_transformer_change
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the destroy of a business hour without name in changes' do
      hypertrail_response = make_hypertrail_response_destroying_business_hour_without_name_in_changes
      transformed = klass.new(hypertrail_response, {}).transform
      expect(transformed).to be_nil
    end
  end
end
