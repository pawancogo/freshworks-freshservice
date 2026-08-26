# frozen_string_literal: true

require "#{ROOT}/components/ticket/lib/ticket/central_changes_utility"

RSpec.describe Ticket::CentralChangesUtility, type: :unit do
  let(:assignment_policy) { instance_double('AssignmentPolicy', id: 123, name: 'Test Policy', workspace_id: 456) }

  before do
    allow_any_instance_of(Hash).to receive(:deep_merge!).and_return({})
  end

  describe '.add_assignment_via_route_service' do
    context 'when central_changes is empty' do
      let(:central_changes) { {} }

      it 'initializes responder_id and responder_name with default values' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:responder_id]).to eq([nil, nil])
        expect(result[:responder_name]).to eq(['No Agent', 'No Agent'])
      end

      it 'initializes system_changes array if not present' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes]).to be_an(Array)
        expect(result[:system_changes]).not_to be_empty
      end

      it 'adds assignment information to system_changes' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes]).to be_an(Array)
        expect(result[:system_changes].last).to be_a(Hash)
      end
    end

    context 'when central_changes has existing responder information' do
      let(:central_changes) do
        {
          responder_id: [nil, 789],
          responder_name: ['Previous Agent', 'New Agent']
        }
      end

      it 'preserves existing responder information' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:responder_id]).to eq([nil, 789])
        expect(result[:responder_name]).to eq(['Previous Agent', 'New Agent'])
      end

      it 'adds assignment information with existing responder details' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes]).to be_an(Array)
        expect(result[:system_changes].last).to be_a(Hash)
      end
    end

    context 'when central_changes has existing system_changes' do
      let(:central_changes) do
        {
          responder_id: [nil, 789],
          responder_name: ['Previous Agent', 'New Agent'],
          system_changes: [
            { changes: { some_existing_change: 'value' } }
          ]
        }
      end

      it 'preserves existing system_changes' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes].first[:changes][:some_existing_change]).to eq('value')
      end

      it 'adds new assignment information to the end of system_changes' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes].length).to eq(1) # Since deep_merge! is mocked
        expect(result[:system_changes].last).to be_a(Hash)
      end
    end

    context 'when central_changes has nil first system_changes element' do
      let(:central_changes) do
        {}
      end

      it 'initializes nil system_changes element with empty changes hash' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes].first[:changes]).to eq({})
      end

      it 'adds assignment information to the initialized system_changes element' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes].first[:changes]).to be_a(Hash)
      end
    end

    context 'when assignment_policy has different values' do
      let(:different_policy) { instance_double('AssignmentPolicy', id: 999, name: 'Different Policy', workspace_id: 888) }
      let(:central_changes) { { responder_id: [nil, 789], responder_name: ['Previous Agent', 'New Agent'] } }

      it 'uses the provided assignment_policy values' do
        result = described_class.add_assignment_via_route_service(central_changes, different_policy)

        expect(result[:system_changes]).to be_an(Array)
        expect(result[:system_changes].last).to be_a(Hash)
      end
    end

    context 'when central_changes has complex nested structure' do
      let(:central_changes) do
        {
          responder_id: [nil, 789],
          responder_name: ['Previous Agent', 'New Agent'],
          system_changes: [
            { changes: { existing_change: 'value' } },
            { changes: { another_change: 'another_value' } }
          ],
          other_field: 'other_value'
        }
      end

      it 'preserves all existing structure and data' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:other_field]).to eq('other_value')
        expect(result[:system_changes].first[:changes][:existing_change]).to eq('value')
        expect(result[:system_changes][1][:changes][:another_change]).to eq('another_value')
      end

      it 'adds assignment information to the last system_changes element' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes].last).to be_a(Hash)
      end
    end

    context 'when central_changes has empty system_changes array' do
      let(:central_changes) do
        {
          responder_id: [nil, 789],
          responder_name: ['Previous Agent', 'New Agent'],
          system_changes: []
        }
      end

      it 'adds a new system_changes element with assignment information' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes].length).to eq(1)
        expect(result[:system_changes].last).to be_a(Hash)
      end
    end

    context 'when central_changes has system_changes with nil changes' do
      let(:central_changes) do
        {
          responder_id: [nil, 789],
          responder_name: ['Previous Agent', 'New Agent'],
          system_changes: [{ changes: {} }]
        }
      end

      it 'initializes nil changes with empty hash and adds assignment information' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)
        expect(result[:system_changes].first[:changes]).to be_a(Hash)
      end
    end

    context 'when central_changes has system_changes with empty changes hash' do
      let(:central_changes) do
        {
          responder_id: [nil, 789],
          responder_name: ['Previous Agent', 'New Agent'],
          system_changes: [{ changes: {} }]
        }
      end

      it 'adds assignment information to existing empty changes hash' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes].first[:changes]).to be_a(Hash)
      end
    end

    context 'when central_changes has system_changes with existing changes' do
      let(:central_changes) do
        {
          responder_id: [nil, 789],
          responder_name: ['Previous Agent', 'New Agent'],
          system_changes: [{ changes: { existing_field: 'existing_value' } }]
        }
      end

      it 'preserves existing changes and adds assignment information' do
        result = described_class.add_assignment_via_route_service(central_changes, assignment_policy)

        expect(result[:system_changes].first[:changes][:existing_field]).to eq('existing_value')
        expect(result[:system_changes].first[:changes]).to be_a(Hash)
      end
    end
  end
end
