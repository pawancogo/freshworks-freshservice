# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Validators::AiAgentDeployValidation, type: :unit do
  let(:account) { Account.current }

  before do
    account.make_current
  end

  describe 'validations' do
    describe 'channel' do
      context 'with valid channel' do
        %w[SLACK MS_TEAMS support_portal].each do |channel|
          it "accepts #{channel}" do
            validator = described_class.new(channel: channel)
            validator.valid?
            expect(validator.errors[:channel]).to be_empty
          end
        end
      end

      context 'with invalid channel' do
        it 'rejects invalid channel' do
          validator = described_class.new(channel: 'invalid_channel')
          validator.valid?
          expect(validator.errors[:channel]).to be_present
        end
      end

      context 'with nil channel' do
        it 'allows nil' do
          validator = described_class.new(channel: nil)
          validator.valid?
          expect(validator.errors[:channel]).to be_empty
        end
      end
    end

    describe 'channel_instance_id' do
      context 'with valid string' do
        it 'accepts string value' do
          validator = described_class.new(channel_instance_id: '29')
          validator.valid?
          expect(validator.errors[:channel_instance_id]).to be_empty
        end
      end

      context 'with nil' do
        it 'allows nil' do
          validator = described_class.new(channel_instance_id: nil)
          validator.valid?
          expect(validator.errors[:channel_instance_id]).to be_empty
        end
      end
    end

    describe 'testing_mode' do
      context 'with boolean values' do
        it 'accepts true' do
          validator = described_class.new(testing_mode: true, testing_group: { users: [1] })
          validator.valid?
          expect(validator.errors[:testing_mode]).to be_empty
        end

        it 'accepts false' do
          validator = described_class.new(testing_mode: false)
          validator.valid?
          expect(validator.errors[:testing_mode]).to be_empty
        end
      end

      context 'with nil' do
        it 'allows nil' do
          validator = described_class.new(testing_mode: nil)
          validator.valid?
          expect(validator.errors[:testing_mode]).to be_empty
        end
      end
    end

    describe 'agent_status' do
      context 'with valid values' do
        %w[draft active].each do |status|
          it "accepts #{status}" do
            validator = described_class.new(agent_status: status)
            validator.valid?
            expect(validator.errors[:agent_status]).to be_empty
          end
        end
      end

      context 'with invalid value' do
        it 'rejects invalid status' do
          validator = described_class.new(agent_status: 'invalid')
          validator.valid?
          expect(validator.errors[:agent_status]).to be_present
        end
      end

      context 'with nil' do
        it 'allows nil' do
          validator = described_class.new(agent_status: nil)
          validator.valid?
          expect(validator.errors[:agent_status]).to be_empty
        end
      end
    end

    describe 'testing_group' do
      context 'with valid structure' do
        it 'accepts hash with users array' do
          validator = described_class.new(testing_group: { users: [1, 2, 3] })
          validator.valid?
          expect(validator.errors[:testing_group]).to be_empty
        end
      end

      context 'with nil' do
        it 'allows nil' do
          validator = described_class.new(testing_group: nil)
          validator.valid?
          expect(validator.errors[:testing_group]).to be_empty
        end
      end
    end
  end

  describe '#validate_testing_group_structure' do
    context 'when users is not an array' do
      it 'adds error' do
        validator = described_class.new(testing_group: { users: 'not_array' })
        validator.valid?
        expect(validator.errors[:testing_group]).to include('users must be an array')
      end
    end

    context 'when users contains non-integer values' do
      it 'adds error' do
        validator = described_class.new(testing_group: { users: ['string', 1] })
        validator.valid?
        expect(validator.errors[:testing_group]).to include('users must contain only integer IDs')
      end
    end

    context 'when users contains only integers' do
      it 'passes validation' do
        validator = described_class.new(testing_group: { users: [1, 2, 3] })
        validator.valid?
        expect(validator.errors[:testing_group]).to be_empty
      end
    end
  end

  describe '#validate_testing_group_users_limit' do
    context 'when users count exceeds limit' do
      it 'adds error' do
        validator = described_class.new(testing_group: { users: (1..21).to_a })
        validator.valid?
        expect(validator.errors[:testing_group]).to include('users cannot exceed 20 members')
      end
    end

    context 'when users count is at limit' do
      it 'passes validation' do
        validator = described_class.new(testing_group: { users: (1..20).to_a })
        validator.valid?
        expect(validator.errors[:testing_group]).to be_empty
      end
    end

    context 'when users count is below limit' do
      it 'passes validation' do
        validator = described_class.new(testing_group: { users: [1, 2, 3] })
        validator.valid?
        expect(validator.errors[:testing_group]).to be_empty
      end
    end

    context 'when users is empty with testing_mode true' do
      it 'adds error' do
        validator = described_class.new(testing_mode: true, testing_group: { users: [] })
        validator.valid?
        expect(validator.errors[:testing_group]).to include('users cannot be empty when testing_mode is enabled')
      end
    end
  end

  describe '#validate_testing_mode_requires_users' do
    context 'when testing_mode is true without testing_group' do
      it 'adds error' do
        validator = described_class.new(testing_mode: true)
        validator.valid?
        expect(validator.errors[:testing_group]).to include('is required when testing_mode is true')
      end
    end

    context 'when testing_mode is true with empty users' do
      it 'adds error' do
        validator = described_class.new(testing_mode: true, testing_group: { users: [] })
        validator.valid?
        expect(validator.errors[:testing_group]).to be_present
      end
    end

    context 'when testing_mode is true with users' do
      it 'passes validation' do
        validator = described_class.new(testing_mode: true, testing_group: { users: [1, 2] })
        validator.valid?
        expect(validator.errors[:testing_group]).to be_empty
      end
    end

    context 'when testing_mode is false' do
      it 'does not require testing_group' do
        validator = described_class.new(testing_mode: false)
        validator.valid?
        expect(validator.errors[:testing_group]).to be_empty
      end
    end
  end

  describe 'MAX_TESTING_GROUP_USERS constant' do
    it 'equals 20' do
      expect(described_class::MAX_TESTING_GROUP_USERS).to eq(20)
    end
  end

  describe 'VALID_CHANNELS constant' do
    it 'matches AiAgentChannelMapping channel keys' do
      expect(described_class::VALID_CHANNELS).to match_array(::AiAgentChannelMapping.channels.keys)
    end
  end

  describe 'VALID_AGENT_STATUSES constant' do
    it 'includes draft and active' do
      expect(described_class::VALID_AGENT_STATUSES).to contain_exactly('draft', 'active')
    end
  end
end
