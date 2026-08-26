# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Problem::Field::Override, type: :feature do
  describe 'class hierarchy' do
    it 'inherits from FormService::Field::Override' do
      expect(described_class.superclass).to eq(::FormService::Field::Override)
    end
  end

  describe '#second_level_field' do
    context 'when record is present' do
      it 'returns the nested field at level 2' do
        nested_field = double('NestedField')
        record = double('Record')
        allow(record).to receive(:second_level_field).and_return(nested_field)

        override = described_class.new(record: record)
        expect(override.second_level_field).to eq(nested_field)
      end

      it 'returns nil when no level 2 nested field exists' do
        record = double('Record')
        allow(record).to receive(:second_level_field).and_return(nil)

        override = described_class.new(record: record)
        expect(override.second_level_field).to be_nil
      end
    end

    context 'when record is nil' do
      it 'returns nil' do
        override = described_class.new(record: nil)
        expect(override.second_level_field).to be_nil
      end
    end
  end

  describe '#third_level_field' do
    context 'when record is present' do
      it 'returns the nested field at level 3' do
        nested_field = double('NestedField')
        record = double('Record')
        allow(record).to receive(:third_level_field).and_return(nested_field)

        override = described_class.new(record: record)
        expect(override.third_level_field).to eq(nested_field)
      end

      it 'returns nil when no level 3 nested field exists' do
        record = double('Record')
        allow(record).to receive(:third_level_field).and_return(nil)

        override = described_class.new(record: record)
        expect(override.third_level_field).to be_nil
      end
    end

    context 'when record is nil' do
      it 'returns nil' do
        override = described_class.new(record: nil)
        expect(override.third_level_field).to be_nil
      end
    end
  end

  describe 'inherited behavior' do
    describe '#id' do
      it 'returns the record id' do
        record = double('Record', id: 42)
        override = described_class.new(record: record)
        expect(override.id).to eq(42)
      end

      it 'returns nil when record is nil' do
        override = described_class.new(record: nil)
        expect(override.id).to be_nil
      end
    end

    describe '#choices' do
      it 'returns the record choices as an array' do
        record = double('Record', choices: { 'Low' => 1, 'High' => 2 })
        override = described_class.new(record: record)
        expect(override.choices).to eq([['Low', 1], ['High', 2]])
      end

      it 'returns an empty array when record is nil' do
        override = described_class.new(record: nil)
        expect(override.choices).to eq([])
      end
    end
  end
end
