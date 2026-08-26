# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::TicketValidation, type: :helper do
  include Ams::Ticket::TicketsTestHelper

  # Add the class-level setup for authlogic
  setup :activate_authlogic

  before do
    # Remove the setup call from here since it's not available in this context
    @account.features.alert_management.create
  end

  # Helper method to create status mocks
  def create_status_mock(status_id:, deleted: false, name: "Test Status", customer_display_name: "Test Display")
    Helpdesk::TicketStatus.new(
      account_id: Account.current.id,
      status_id: status_id,
      deleted: deleted,
      name: name,
      customer_display_name: customer_display_name,
      position: 1
    )
  end

  describe '#call' do
    it 'returns Update validator instance for update action' do
      params = { action: 'update', status: 2, priority: 1 }
      validator = described_class.call(params)

      expect(validator).to be_an_instance_of(Ams::TicketValidation::Update)
    end
  end

  describe Ams::TicketValidation::Update do
    let(:base_params) { { action: 'update', priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] } }

    describe 'status validation' do
      context 'with valid status values' do
        it 'validates successfully with status from account ticket_status_values_from_cache' do
          # Mock valid status values using create_status_mock
          valid_status_id = 2
          status_mock = create_status_mock(status_id: valid_status_id, deleted: false)
          allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([status_mock])

          params = base_params.merge(status: valid_status_id)
          validator = described_class.new(params)

          expect(validator.valid?).to be true
          expect(validator.errors[:status]).to be_empty
        end

        it 'validates successfully with multiple valid statuses' do
          # Mock multiple status values with mix of deleted and non-deleted using create_status_mock
          valid_status_id = 3
          valid_status_mock = create_status_mock(status_id: valid_status_id, deleted: false)
          deleted_status_mock = create_status_mock(status_id: 5, deleted: true)
          another_valid_status_mock = create_status_mock(status_id: 6, deleted: false)

          allow(Account.current).to receive(:ticket_status_values_from_cache)
                                      .and_return([valid_status_mock, deleted_status_mock, another_valid_status_mock])

          params = base_params.merge(status: valid_status_id)
          validator = described_class.new(params)

          expect(validator.valid?).to be true
          expect(validator.errors[:status]).to be_empty
        end

        it 'validates successfully with string status when allow_string_param is true' do
          # Mock valid status values using create_status_mock
          valid_status_id = 4
          status_mock = create_status_mock(status_id: valid_status_id, deleted: false)
          allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([status_mock])

          params = base_params.merge(status: valid_status_id.to_s)
          validator = described_class.new(params, nil, true) # allow_string_param = true

          expect(validator.valid?).to be true
          expect(validator.errors[:status]).to be_empty
        end
      end

      context 'with invalid status values' do
        it 'fails validation with status not in account ticket_status_values_from_cache' do
          # Mock valid status values that don't include the status we're trying to validate
          valid_status_mock = create_status_mock(status_id: 2, deleted: false)
          allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([valid_status_mock])

          invalid_status_id = Faker::Number.number(digits: 2) + 10 # Ensure it's outside the mocked range
          params = base_params.merge(status: invalid_status_id)
          validator = described_class.new(params)

          expect(validator.valid?).to be false
          expect(validator.errors[:status]).to be_present
        end

        it 'fails validation with deleted status' do
          # Mock status values where the status is marked as deleted
          deleted_status_id = 4
          deleted_status_mock = create_status_mock(status_id: deleted_status_id, deleted: true)
          valid_status_mock = create_status_mock(status_id: 2, deleted: false)
          allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([deleted_status_mock, valid_status_mock])

          params = base_params.merge(status: deleted_status_id)
          validator = described_class.new(params)

          expect(validator.valid?).to be false
          expect(validator.errors[:status]).to be_present
        end

        it 'fails validation with nil status' do
          params = base_params.merge(status: nil)
          validator = described_class.new(params)

          expect(validator.valid?).to be false
          expect(validator.errors[:status]).to be_present
        end

        it 'fails validation with non-integer status when allow_string_param is false' do
          # Mock valid status values using create_status_mock
          valid_status_mock = create_status_mock(status_id: 2, deleted: false)
          allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([valid_status_mock])

          params = base_params.merge(status: 'invalid_status')
          validator = described_class.new(params, nil, false) # allow_string_param = false

          expect(validator.valid?).to be false
          expect(validator.errors[:status]).to be_present
        end
      end

      context 'with custom statuses' do
        it 'validates successfully with custom status from account cache' do
          # Mock custom status values that might be account-specific
          custom_status_id = Faker::Number.number(digits: 2) + 10 # Custom status ID outside default range
          custom_status_mock = create_status_mock(status_id: custom_status_id, deleted: false)
          default_status_mock = create_status_mock(status_id: 2, deleted: false)

          allow(Account.current).to receive(:ticket_status_values_from_cache)
                                      .and_return([custom_status_mock, default_status_mock])

          params = base_params.merge(status: custom_status_id)
          validator = described_class.new(params)

          expect(validator.valid?).to be true
          expect(validator.errors[:status]).to be_empty
        end

        it 'fails validation with custom status not in account cache' do
          # Mock account cache with only default statuses, no custom ones
          default_status_mock = create_status_mock(status_id: 2, deleted: false)
          another_default_status_mock = create_status_mock(status_id: 3, deleted: false)

          allow(Account.current).to receive(:ticket_status_values_from_cache)
                                      .and_return([default_status_mock, another_default_status_mock])

          # Try to validate with a custom status ID not in the account's cache
          custom_status_id = Faker::Number.number(digits: 2) + 10
          params = base_params.merge(status: custom_status_id)
          validator = described_class.new(params)

          expect(validator.valid?).to be false
          expect(validator.errors[:status]).to be_present
        end

        it 'fails validation with deleted custom status' do
          # Mock custom status that is marked as deleted
          deleted_custom_status_id = Faker::Number.number(digits: 2) + 10
          deleted_custom_status_mock = create_status_mock(status_id: deleted_custom_status_id, deleted: true)
          active_custom_status_mock = create_status_mock(status_id: 201, deleted: false)
          default_status_mock = create_status_mock(status_id: 2, deleted: false)

          allow(Account.current).to receive(:ticket_status_values_from_cache)
                                      .and_return([deleted_custom_status_mock, active_custom_status_mock, default_status_mock])

          params = base_params.merge(status: deleted_custom_status_id)
          validator = described_class.new(params)

          expect(validator.valid?).to be false
          expect(validator.errors[:status]).to be_present
        end

        it 'validates successfully with mix of default and custom statuses in cache' do
          # Mock scenario with both default and custom statuses
          default_status_id = 2
          custom_status_id = Faker::Number.number(digits: 2) + 10
          another_custom_status_id = custom_status_id + 10

          default_status_mock = create_status_mock(status_id: default_status_id, deleted: false)
          custom_status_mock = create_status_mock(status_id: custom_status_id, deleted: false)
          another_custom_status_mock = create_status_mock(status_id: another_custom_status_id, deleted: false)
          deleted_custom_status_mock = create_status_mock(status_id: 302, deleted: true)

          allow(Account.current).to receive(:ticket_status_values_from_cache)
                                      .and_return([default_status_mock, custom_status_mock, another_custom_status_mock, deleted_custom_status_mock])

          # Test validating with custom status
          params = base_params.merge(status: custom_status_id)
          validator = described_class.new(params)

          expect(validator.valid?).to be true
          expect(validator.errors[:status]).to be_empty
        end

        it 'validates custom status IDs with string conversion' do
          # Mock custom status with string-to-integer conversion
          custom_status_id = Faker::Number.number(digits: 2) + 10
          custom_status_mock = create_status_mock(status_id: custom_status_id, deleted: false)

          allow(Account.current).to receive(:ticket_status_values_from_cache)
                                      .and_return([custom_status_mock])

          # Pass custom status as string
          params = base_params.merge(status: custom_status_id.to_s)
          validator = described_class.new(params, nil, true) # allow_string_param = true

          expect(validator.valid?).to be true
          expect(validator.errors[:status]).to be_empty
        end

        it 'handles edge case with very high custom status IDs' do
          # Mock custom status with high ID (edge case)
          high_custom_status_id = Faker::Number.number(digits: 5)
          high_custom_status_mock = create_status_mock(status_id: high_custom_status_id, deleted: false)

          allow(Account.current).to receive(:ticket_status_values_from_cache)
                                      .and_return([high_custom_status_mock])

          params = base_params.merge(status: high_custom_status_id)
          validator = described_class.new(params)

          expect(validator.valid?).to be true
          expect(validator.errors[:status]).to be_empty
        end
      end

      context 'with default statuses' do
        it 'validates successfully with default status IDs' do
          # Test each default status ID
          default_statuses = [
            Ticket::TicketField::TicketStatus::OPEN,
            Ticket::TicketField::TicketStatus::PENDING,
            Ticket::TicketField::TicketStatus::RESOLVED,
            Ticket::TicketField::TicketStatus::CLOSED
          ]

          default_statuses.each do |status_id|
            status_mock = create_status_mock(status_id: status_id, deleted: false)
            allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([status_mock])

            params = base_params.merge(status: status_id)
            validator = described_class.new(params)

            expect(validator.valid?).to be true
            expect(validator.errors[:status]).to be_empty
          end
        end
      end
    end

    describe 'priority validation' do
      it 'validates successfully with valid priority' do
        valid_status_mock = create_status_mock(status_id: 2, deleted: false)
        allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([valid_status_mock])

        params = base_params.merge(status: 2, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        validator = described_class.new(params)

        expect(validator.valid?).to be true
        expect(validator.errors[:priority]).to be_empty
      end

      it 'fails validation with invalid priority' do
        valid_status_mock = create_status_mock(status_id: 2, deleted: false)
        allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([valid_status_mock])

        params = base_params.merge(status: 2, priority: Faker::Number.number(digits: 3))
        validator = described_class.new(params)

        expect(validator.valid?).to be false
        expect(validator.errors[:priority]).to be_present
      end
    end

    describe 'combined validation' do
      it 'validates successfully with both valid status and priority' do
        # Mock custom and default statuses
        custom_status_id = Faker::Number.number(digits: 2) + 10
        custom_status_mock = create_status_mock(status_id: custom_status_id, deleted: false)
        default_status_mock = create_status_mock(status_id: 2, deleted: false)

        allow(Account.current).to receive(:ticket_status_values_from_cache)
                                    .and_return([custom_status_mock, default_status_mock])

        params = {
          action: 'update',
          status: custom_status_id,
          priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
        }
        validator = described_class.new(params)

        expect(validator.valid?).to be true
        expect(validator.errors).to be_empty
      end

      it 'fails validation when status is valid but priority is invalid' do
        valid_status_mock = create_status_mock(status_id: 2, deleted: false)
        allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([valid_status_mock])

        params = {
          action: 'update',
          status: 2,
          priority: Faker::Number.number(digits: 3) + 10 # Invalid priority
        }
        validator = described_class.new(params)

        expect(validator.valid?).to be false
        expect(validator.errors[:status]).to be_empty
        expect(validator.errors[:priority]).to be_present
      end

      it 'fails validation when priority is valid but status is invalid' do
        valid_status_mock = create_status_mock(status_id: 2, deleted: false)
        allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([valid_status_mock])

        params = {
          action: 'update',
          status: Faker::Number.number(digits: 2) + 10, # Invalid status
          priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
        }
        validator = described_class.new(params)

        expect(validator.valid?).to be false
        expect(validator.errors[:status]).to be_present
        expect(validator.errors[:priority]).to be_empty
      end
    end
  end
end
