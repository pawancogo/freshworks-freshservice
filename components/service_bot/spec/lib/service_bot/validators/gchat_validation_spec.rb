# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Validators::GchatValidation, type: :unit do
  def build_validator(params = {})
    described_class.new(ActionController::Parameters.new(params))
  end

  describe 'MAX_TESTING_GROUP_USERS' do
    it 'equals 20' do
      expect(described_class::MAX_TESTING_GROUP_USERS).to eq(20)
    end
  end

  describe 'boolean validations' do
    %i[
      agent_updated reply_added note_added status_or_priority_changed group_updated
      service_request agent_change_approval requester_ticket_reply_added requester_ticket_resolved
      requester_service_request_approval requester_change_approval
      mandate_business_rules auto_incident_creation virtual_agent opt_for_advance_va testing_mode
    ].each do |field|
      context "#{field}" do
        it 'is valid when true' do
          validator = build_validator(field => true)
          validator.valid?
          expect(validator.errors[field]).to be_empty
        end

        it 'is valid when false' do
          validator = build_validator(field => false)
          validator.valid?
          expect(validator.errors[field]).to be_empty
        end

        it 'is valid when nil (not provided)' do
          validator = build_validator({})
          validator.valid?
          expect(validator.errors[field]).to be_empty
        end

        it 'is invalid when given a non-boolean value' do
          validator = build_validator(field => 'string_value')
          expect(validator.valid?).to be false
          expect(validator.errors[field]).to be_present
        end
      end
    end
  end

  describe 'testing_group validation' do
    it 'is valid when testing_group is a Hash' do
      validator = build_validator(testing_group: { 'users' => [1, 2] })
      validator.valid?
      expect(validator.errors[:testing_group]).to be_empty
    end

    it 'is invalid when testing_group is not a Hash' do
      validator = build_validator(testing_group: 'not_a_hash')
      expect(validator.valid?).to be false
      expect(validator.errors[:testing_group]).to be_present
    end

    it 'is valid when testing_group has users as Array' do
      validator = build_validator(testing_group: { 'users' => [1] })
      validator.valid?
      expect(validator.errors[:testing_group]).to be_empty
    end
  end

  describe '#validate_testing_group_users_limit' do
    it 'is valid when testing_group is blank' do
      validator = build_validator({})
      validator.valid?
      expect(validator.errors[:testing_group_users]).to be_empty
    end

    it 'is valid when testing_group users is not an Array' do
      validator = build_validator(testing_group: { 'users' => 'not_array' })
      validator.valid?
      expect(validator.errors[:testing_group_users]).to be_empty
    end

    it 'is valid when users count is 1' do
      validator = build_validator(testing_group: { 'users' => [1] })
      validator.valid?
      expect(validator.errors[:testing_group_users]).to be_empty
    end

    it 'is valid when users count equals MAX_TESTING_GROUP_USERS' do
      users = (1..20).to_a
      validator = build_validator(testing_group: { 'users' => users })
      validator.valid?
      expect(validator.errors[:testing_group_users]).to be_empty
    end

    it 'is invalid when users count exceeds MAX_TESTING_GROUP_USERS' do
      users = (1..21).to_a
      validator = build_validator(testing_group: { 'users' => users })
      expect(validator.valid?).to be false
      expect(validator.errors[:testing_group_users]).to be_present
    end

    it 'is invalid when users array is empty' do
      validator = build_validator(testing_group: { 'users' => [] })
      expect(validator.valid?).to be false
      expect(validator.errors[:testing_group_users]).to be_present
    end
  end

  describe 'overall validation' do
    it 'is valid with no params' do
      validator = build_validator({})
      expect(validator.valid?).to be true
    end

    it 'is valid with all boolean fields set to true' do
      params = {
        virtual_agent: true,
        mandate_business_rules: true,
        auto_incident_creation: true,
        testing_mode: true
      }
      validator = build_validator(params)
      expect(validator.valid?).to be true
    end

    it 'collects multiple errors when multiple fields are invalid' do
      validator = build_validator(virtual_agent: 'bad', mandate_business_rules: 'bad')
      validator.valid?
      expect(validator.errors[:virtual_agent]).to be_present
      expect(validator.errors[:mandate_business_rules]).to be_present
    end
  end
end
