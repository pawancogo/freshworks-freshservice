# frozen_string_literal: true

require 'rails_helper'
module Csat
  RSpec.describe SurveyTriggerValidation, type: :model do
    let(:valid_params) do
      {
        name: Faker::Lorem.word,
        trigger_type: SurveyTrigger.trigger_types['transactional'],
        survey_id: Faker::Lorem.word,
        channels: [
          {
            id: Faker::Lorem.word,
            type: Constants::ALLOWED_CHANNEL_TYPES.sample
          }
        ],
        survey: {
          name: Faker::Lorem.sentence,
          state: %w[DRAFT ACTIVE].sample,
          api_name: Faker::Lorem.word,
          workspace_id: "#{@primary_workspace.display_id}"
        },
        event: {
          name: Faker::Lorem.word,
          from: Time.zone.now,
          to: Time.zone.now + 1.hour
        },
        condition_data: {
          all: [
            { name: 'responder_id', operator: 'is', value: Faker::Number.number(digits: 10) },
            { name: 'subject', operator: 'contains', value: Faker::Lorem.word }
          ],
          any: [
            { name: 'priority', operator: 'is', value: Faker::Lorem.word }
          ]
        },
        regulate: {
          count: Faker::Number.between(from: 1, to: Constants::MAX_REGULATION_COUNT),
          expiry: Faker::Number.between(from: 1, to: Constants::REGULATION_EXPIRY_LIMIT)
        },
        survey_link_expiry_in_days: Faker::Number.between(from: 1, to: 30),
        reminder_days: [1, 10],
        audience: %w[requester requester_for].sample(2)
      }
    end

    let(:valid_scheduled_params) do
      valid_params.deep_dup.merge(
        trigger_type: SurveyTrigger.trigger_types['scheduled'],
        event: 'custom',
        audience: 'agents',
        schedule: {
          frequency: 'days',
          interval: Faker::Number.between(from: 1, to: 12).to_s,
          ends_after: Faker::Number.between(from: 1, to: 30),
          start_date: Faker::Time.forward(days: 5).iso8601
        }
      )
    end

    context 'with valid data' do
      it 'is valid with all correct fields' do
        validator = SurveyTriggerValidation.new(valid_params)
        expect(validator.valid?(:create)).to(be_truthy)
      end

      it 'is valid with optional fields set to nil' do
        params = valid_params.deep_dup
        validator = SurveyTriggerValidation.new(params.merge(reminder_days: nil))
        expect(validator.valid?(:create)).to(be_truthy)
      end
    end

    context 'with missing required fields' do
      it 'should throw error' do
        params = { trigger_type: SurveyTrigger.trigger_types['scheduled'] }
        validator = SurveyTriggerValidation.new(params)
        expect(validator.valid?(:create)).to(be_falsey)
        [:name, :survey_id, :channels, :survey, :event, :audience, :schedule].each do |field|
          expect(validator.errors).to be_of_kind(field, :missing_field)
        end
      end
    end

    context 'with invalid data types' do
      it 'is invalid with non-string name' do
        params = { name: [] }
        validator = SurveyTriggerValidation.new(params)
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:name, :blank)
      end

      it 'is invalid with non-string survey_id' do
        params = valid_params.deep_dup
        validator = SurveyTriggerValidation.new(params.merge(survey_id: 123))
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:survey_id, :datatype_mismatch)
      end

      it 'is invalid with non-array channels' do
        params = valid_params.deep_dup
        validator = SurveyTriggerValidation.new(params.merge(channels: 'invalid'))
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:channels, :datatype_mismatch)
      end

      it 'is invalid when deleted is not a boolean' do
        params = valid_params.deep_dup
        params[:channels].first[:deleted] = 'not_a_boolean' # Invalid data type for deleted key
        validator = SurveyTriggerValidation.new(params)
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors[:channels]).to include('It should be of type Boolean')
      end

      it 'is invalid with non-hash survey' do
        params = valid_params.deep_dup
        validator = SurveyTriggerValidation.new(params.merge(survey: 'invalid'))
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:survey, :datatype_mismatch)
      end

      it 'is invalid with non-hash event' do
        params = valid_params.deep_dup
        validator = SurveyTriggerValidation.new(params.merge(event: 'invalid'))
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:event, :datatype_mismatch)
      end

      it 'is invalid with non-array audience' do
        params = valid_params.deep_dup
        validator = SurveyTriggerValidation.new(params.merge(audience: 'invalid'))
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:audience, :datatype_mismatch)
      end
    end

    context 'with invalid field constraints' do
      it 'is invalid with name longer than max length' do
        params = { name: 'a' * (ApiConstants::MAX_LENGTH_STRING + 1) }
        validator = SurveyTriggerValidation.new(params)
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:name, :too_long_too_short)
      end

      it 'is invalid with survey_id longer than max length' do
        params = valid_params.deep_dup
        validator = SurveyTriggerValidation.new(params.merge(survey_id: 'a' * (ApiConstants::MAX_LENGTH_STRING + 1)))
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:survey_id, :too_long_too_short)
      end

      it 'is invalid with trigger_type not in allowed list' do
        params = valid_params.deep_dup
        validator = SurveyTriggerValidation.new(params.merge(trigger_type: 'invalid_trigger_type'))
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:trigger_type, :not_included)
      end

      it 'is invalid with channels.type not in allowed list' do
        params = valid_params.deep_dup
        params[:channels].first[:type] = 'invalid_channel_type'
        validator = SurveyTriggerValidation.new(params)
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:channels, :not_included)
      end

      it 'is invalid with regulate.count out of allowed range' do
        params = valid_params.deep_dup
        params[:regulate][:count] = Constants::MAX_REGULATION_COUNT + 1
        validator = SurveyTriggerValidation.new(params)
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:regulate, :datatype_mismatch)
      end

      it 'is invalid with regulate.expiry out of allowed range' do
        params = valid_params.deep_dup
        params[:regulate][:expiry] = Constants::REGULATION_EXPIRY_LIMIT + 1
        validator = SurveyTriggerValidation.new(params)
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:regulate, :datatype_mismatch)
      end

      it 'is invalid with survey_link_expiry_in_days out of allowed range' do
        params = valid_params.deep_dup
        validator = SurveyTriggerValidation.new(params.merge(survey_link_expiry_in_days: 1000))
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:survey_link_expiry_in_days, :datatype_mismatch)
      end
    end

    context 'with nested hashes and arrays' do
      it 'is invalid with invalid data in condition_data' do
        params = valid_params.deep_dup
        params[:condition_data][:all].first[:name] = nil
        validator = SurveyTriggerValidation.new(params)
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:condition_data, :datatype_mismatch)
      end
    end

    context 'with edge cases' do
      it 'is invalid with minimum boundary value for name' do
        params = { name: '' }
        validator = SurveyTriggerValidation.new(params)
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:name, :blank)
      end

      it 'is invalid with empty arrays in audience' do
        params = valid_params.deep_dup
        validator = SurveyTriggerValidation.new(params.merge(trigger_type: SurveyTrigger.trigger_types['transactional'], audience: []))
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors).to be_of_kind(:audience, :blank)
      end
    end

    context 'with scheduled trigger' do
      context 'with valid data' do
        it 'is valid with correct schedule fields' do
          validator = SurveyTriggerValidation.new(valid_scheduled_params)
          expect(validator.valid?(:create)).to(be_truthy)
        end
      end

      context 'with missing required fields' do
        it 'is invalid when schedule is missing' do
          params = valid_scheduled_params.deep_dup
          params.delete(:schedule)
          validator = SurveyTriggerValidation.new(params)
          expect(validator.valid?(:create)).to(be_falsey)
          expect(validator.errors[:schedule].first).to include('This field cannot be empty')
        end

        it 'is invalid when frequency is missing' do
          params = valid_scheduled_params.deep_dup
          params[:schedule].delete(:frequency)
          validator = SurveyTriggerValidation.new(params)
          expect(validator.valid?(:create)).to(be_falsey)
          expect(validator.errors[:frequency]).to include('is invalid')
        end
      end

      context 'with invalid data types' do
        it 'is invalid with non-string frequency' do
          params = valid_scheduled_params.deep_dup
          params[:schedule][:frequency] = 123
          validator = SurveyTriggerValidation.new(params)
          expect(validator.valid?(:create)).to(be_falsey)
          expect(validator.errors[:frequency]).to include('is invalid')
        end

        it 'is invalid with non-integer interval' do
          params = valid_scheduled_params.deep_dup
          params[:schedule][:interval] = 'invalid'
          validator = SurveyTriggerValidation.new(params)
          expect(validator.valid?(:create)).to(be_falsey)
          expect(validator.errors[:interval]).to include('This field can only contain values between 1 and 365')
        end

        it 'is invalid with non-integer ends_after' do
          params = valid_scheduled_params.deep_dup
          params[:schedule][:ends_after] = 'invalid'
          validator = SurveyTriggerValidation.new(params)
          expect(validator.valid?(:create)).to(be_falsey)
          expect(validator.errors[:ends_after]).to include('This field can only contain values between 1 and 365')
        end
      end

      context 'with invalid field constraints' do
        Constants::SCHEDULE_FREQUENCY.each do |frequency|
          max_interval_const = "Csat::Constants::MAX_#{frequency.upcase}"
          max_ends_after_const = "Csat::Constants::MAX_#{frequency.upcase}_CUTOFF"
          context "with frequency '#{frequency}'" do
            it "is invalid with interval greater than max allowed for #{frequency}" do
              params = valid_scheduled_params.deep_dup
              params[:schedule][:frequency] = frequency
              params[:schedule][:interval] = (Object.const_get(max_interval_const)).to_i + 1
              validator = SurveyTriggerValidation.new(params)
              expect(validator.valid?(:create)).to(be_falsey)
              expect(validator.errors[:interval]).to include('is invalid')
            end

            it "is invalid with ends_after greater than max allowed for #{frequency}" do
              params = valid_scheduled_params.deep_dup
              params[:schedule][:frequency] = frequency
              params[:schedule][:week_occurrence] = Array.wrap('MONDAY') if frequency.eql?('weeks')
              params[:schedule][:week_occurrence] = 'last' if frequency.eql?('months')
              params[:schedule][:ends_after] = (Object.const_get(max_ends_after_const)).to_i + 1
              validator = SurveyTriggerValidation.new(params)
              expect(validator.valid?(:create)).to(be_falsey)
              expect(validator.errors[:ends_after]).to include("This field can only contain values between 1 and #{(Object.const_get(max_ends_after_const)).to_i}")
            end
          end
        end
      end
    end

    context 'with survey trigger limit exceeded' do
      before do
        stub_const('Csat::Constants::MAX_SURVEY_TRIGGER_LIMIT', 3)
        @agent.make_current
      end
      it 'is invalid with more than the allowed survey triggers for a survey' do
        survey_id = valid_params[:survey_id]
        FactoryBot.create_list(:csat_survey_trigger, 3, survey_id: survey_id)
        validator = SurveyTriggerValidation.new(valid_params)
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors[:base]).to include('Maximum number of 3 triggers per survey is reached')
      end

      it 'should validate max limit based on special account limit set' do
        survey_trigger_limit = Itil::RedisKeys::CSAT_SURVEY_TRIGGER_LIMIT % {account_id: Account.current.id}
        $redis_others.set(survey_trigger_limit, 1)
        survey_id = valid_params[:survey_id]
        FactoryBot.create_list(:csat_survey_trigger, 3, survey_id: survey_id)
        validator = SurveyTriggerValidation.new(valid_params)
        expect(validator.valid?(:create)).to(be_falsey)
        expect(validator.errors[:base]).to include('Maximum number of 1 triggers per survey is reached')
      end
    end

    context 'validate active channel presence' do
      subject { validator.valid?(:quick_assign) }

      let(:validator) { SurveyTriggerValidation.new(valid_params.merge(active: active)) }
      let(:existing_survey_trigger) { FactoryBot.create(:csat_survey_trigger) }

      before do
        existing_survey_trigger.update(channels: channels)
        validator.instance_variable_set('@item', existing_survey_trigger)
      end

      context 'when active is false' do
        let(:active) { false }
        let(:channels) { [] }

        it 'does not add an error' do
          subject
          expect(validator.errors[:active]).to be_empty
        end
      end

      context 'when active is true and non-hidden channels exist' do
        let(:active) { true }
        let(:channels) do
          [
            { 'id': 'SC_-1', 'type': 'EMAIL' },
            { 'id': 'SC_-2', 'type': 'EMAIL_EMBED', 'hidden': 'true' }
          ]
        end

        it 'does not add an error' do
          subject
          expect(validator.errors[:active]).to be_empty
        end
      end

      context 'when active is true but all channels are hidden' do
        let(:active) { true }
        let(:channels) { [{ 'id': 'SC_-2', 'type': 'EMAIL_EMBED', 'hidden': 'true' }] }

        it 'adds an active_channel_not_present error' do
          subject
          expect(validator.errors[:active]).to include(I18n.t('errors.messages.active_channel_not_present'))
        end
      end
    end

    context 'validate_month_occurrence & validate_months_attributes' do
      subject { described_class.new(valid_params) }

      it 'returns true for 0' do
        expect(subject.send(:validate_month_occurrence, 0)).to be true
      end

      it 'returns true for valid day in month' do
        expect(subject.send(:validate_month_occurrence, 15)).to be true
      end

      it 'adds error and returns false for invalid value' do
        subject.send(:validate_month_occurrence, 32)
        expect(subject.errors[:month_occurrence]).to eq([{ message: :min_max_exceeded, code: :invalid_value, min_value: 1, max_value: 31 }])
      end

      it 'add errors when month_occurences is invalid' do
        request_params = valid_scheduled_params
        request_params[:schedule][:month_occurence] = 0
        subject = described_class.new(request_params)
        subject.send(:validate_months_attributes)
        expect(subject.errors[:frequency]).to eq([{ message: 'week_occurrence or month_occurrence is mandatory', code: :invalid_value }])
      end
    end

    describe '# validate_array' do
      subject { described_class.new(valid_params) }

      let(:field) { :day_list }
      let(:valid_list) { Constants::DAY_LIST }

      context 'when value is not an array' do
        let(:value) { 'not_an_array' }

        it 'adds datatype_mismatch error and returns false' do
          expect(subject.send(:validate_array, field, value, valid_list)).to be_nil
          expect(subject.errors.details[field]).to eq([{ error: :invalid, code: :datatype_mismatch }])
        end
      end

      context 'when value is an array but includes invalid items' do
        let(:value) { %w(MONDAY INVALID_MONTH) }

        it 'adds not_included error and returns false' do
          expect(subject.send(:validate_array, field, value, valid_list)).to be_nil
          expect(subject.errors.details[field]).to eq([{ error: :invalid, code: :not_included, list: valid_list }])
        end
      end

      context 'when value is a valid array subset' do
        let(:value) { %w(MONDAY TUESDAY) }

        it 'returns true with no errors' do
          expect(subject.send(:validate_array, field, value, valid_list)).to eq(true)
          expect(subject.errors[field]).to be_empty
        end
      end

      context 'when value is an empty array' do
        let(:value) { [] }

        it 'returns true (empty array is valid)' do
          expect(subject.send(:validate_array, field, value, valid_list)).to eq(true)
          expect(subject.errors[field]).to be_empty
        end
      end
    end
  end
end
