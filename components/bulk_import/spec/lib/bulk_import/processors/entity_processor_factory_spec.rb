# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ::BulkImport::Processors::EntityProcessorFactory, type: :unit do

  let(:args) { { job_id: 'test_job', payload_json: '{"test": "data"}', account_id: 123 } }

  describe '.get_processor' do
    context 'with valid entity type' do
      it 'returns ticket processor for ticket entity type' do
        processor = described_class.get_processor(:ticket, args)
        expect(processor).to be_an_instance_of(BulkImport::Processors::TicketEntityProcessor)
      end

      it 'returns processor for symbol entity type' do
        processor = described_class.get_processor(:ticket, args)
        expect(processor).to be_an_instance_of(BulkImport::Processors::TicketEntityProcessor)
      end

      it 'returns processor for symbol entity type' do
        processor = described_class.get_processor(:ticket, args)
        expect(processor).to be_an_instance_of(BulkImport::Processors::TicketEntityProcessor)
      end
    end

    context 'with invalid entity type' do
      it 'raises ArgumentError for unknown entity type' do
        expect { described_class.get_processor('unknown_type', args) }.to raise_error(
          ArgumentError, 'No processor found for entity type: unknown_type'
        )
      end

      it 'raises ArgumentError for nil entity type' do
        expect { described_class.get_processor(nil, args) }.to raise_error(
          ArgumentError, 'No processor found for entity type: '
        )
      end

      it 'raises ArgumentError for empty string entity type' do
        expect { described_class.get_processor('', args) }.to raise_error(
          ArgumentError, 'No processor found for entity type: '
        )
      end
    end

    context 'when processor class does not exist' do
      before do
        stub_const("#{described_class}::PROCESSORS", {
          'nonexistent' => 'BulkImport::NonExistentProcessor'
        })
      end

      it 'raises ArgumentError with NameError details' do
        expect { described_class.get_processor('nonexistent', args) }.to raise_error(
          ArgumentError, /Processor class not found: BulkImport::NonExistentProcessor/
        )
      end
    end

    context 'processor instantiation' do
      let(:mock_processor_class) { double('ProcessorClass') }
      let(:mock_processor_instance) { double('ProcessorInstance') }

      before do
        stub_const("#{described_class}::PROCESSORS", {
          'test_type' => 'TestProcessor'
        })
        stub_const('TestProcessor', mock_processor_class)
        allow(mock_processor_class).to receive(:new).and_return(mock_processor_instance)
      end

      it 'creates new instance of processor class with args' do
        expect(mock_processor_class).to receive(:new).with(args)
        described_class.get_processor('test_type', args)
      end

      it 'returns processor instance' do
        processor = described_class.get_processor('test_type', args)
        expect(processor).to eq(mock_processor_instance)
      end
    end
  end

  describe 'PROCESSORS constant' do
    it 'is frozen' do
      expect(described_class::PROCESSORS).to be_frozen
    end

    it 'contains ticket processor mapping' do
      expect(described_class::PROCESSORS).to include(
        ticket: 'BulkImport::Processors::TicketEntityProcessor'
      )
    end

    it 'contains only symbol keys' do
      described_class::PROCESSORS.each_key do |key|
        expect(key).to be_a(Symbol)
      end
    end

    it 'contains only string values' do
      described_class::PROCESSORS.values.each do |value|
        expect(value).to be_a(String)
      end
    end
  end

  describe 'supported entity types' do
    it 'supports ticket entity type' do
      expect { described_class.get_processor(:ticket, args) }.not_to raise_error
    end

    # Test for future entity types
    described_class::PROCESSORS.each_key do |entity_type|
      it "supports #{entity_type} entity type" do
        expect { described_class.get_processor(entity_type, args) }.not_to raise_error
      end
    end
  end

  describe 'error handling edge cases' do
    context 'with case sensitivity' do
      it 'is case sensitive for entity types' do
        expect { described_class.get_processor('Ticket', args) }.to raise_error(
          ArgumentError, 'No processor found for entity type: Ticket'
        )
      end

      it 'is case sensitive for entity types (uppercase)' do
        expect { described_class.get_processor('TICKET', args) }.to raise_error(
          ArgumentError, 'No processor found for entity type: TICKET'
        )
      end
    end
  end
end
