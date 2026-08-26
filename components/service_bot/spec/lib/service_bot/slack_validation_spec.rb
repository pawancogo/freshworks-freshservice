# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ServiceBot::Validators::SlackValidation, type: :model do

  let(:params) do
    {
      ticket_status_change: true,
      ticket_reply: false,
      sr_approval: true,
      change_approval: false,
      mandate_business_rules: true,
      auto_incident_creation: false,
      testing_group: HashWithIndifferentAccess.new(testing_group)
    }
  end
  let(:testing_group) { { users: Array.new(20, 'user') } }
  let(:slack_validation) { described_class.new(params) }

  describe '#validations' do
    it 'validates ticket_status_change as Boolean' do
      expect(slack_validation.ticket_status_change).to be_in([true, false])
    end

    it 'validates ticket_reply as Boolean' do
      expect(slack_validation.ticket_reply).to be_in([true, false])
    end

    it 'validates sr_approval as Boolean' do
      expect(slack_validation.sr_approval).to be_in([true, false])
    end

    it 'validates change_approval as Boolean' do
      expect(slack_validation.change_approval).to be_in([true, false])
    end

    it 'validates mandate_business_rules as Boolean' do
      expect(slack_validation.mandate_business_rules).to be_in([true, false])
    end

    it 'validates va_auto_incident_creation as Boolean' do
      expect(slack_validation.auto_incident_creation).to be_in([true, false])
    end
  end

  describe '#validate_testing_group_users_limit' do
    context 'when testing_group has users' do
      it 'is valid when number of users is within limit' do
        slack_validation.validate
        expect(slack_validation.errors[:testing_group_users]).to be_empty
      end

      it 'is invalid when number of users exceeds limit' do
        params[:testing_group][:users] = Array.new(21, 'user')
        slack_validation.validate
        expect(slack_validation.errors[:testing_group_users]).not_to be_empty
      end
    end

    context 'when testing_group is nil or missing users' do
      it 'does not add an error if testing_group is nil' do
        params[:testing_group] = nil
        slack_validation.validate
        expect(slack_validation.errors[:testing_group_users]).to be_empty
      end

      it 'does not add an error if users key is missing' do
        params[:testing_group] = {}
        slack_validation.validate
        expect(slack_validation.errors[:testing_group_users]).to be_empty
      end

      it 'does not add an error if users is not an array' do
        params[:testing_group] = { users: 'not an array' }
        slack_validation.validate
        expect(slack_validation.errors[:testing_group_users]).to be_empty
      end
    end
  end
end
