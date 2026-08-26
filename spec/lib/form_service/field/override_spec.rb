# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FormService::Field::Override, type: :feature do
  describe '#initialize' do
    it 'accepts a record keyword argument' do
      record = double('Record')
      override = described_class.new(record: record)
      expect(override).to be_a(described_class)
    end
  end

  describe '#id' do
    context 'when record responds to id' do
      it 'returns the record id' do
        record = double('Record', id: 42)
        override = described_class.new(record: record)
        expect(override.id).to eq(42)
      end
    end

    context 'when record is nil' do
      it 'returns nil' do
        override = described_class.new(record: nil)
        expect(override.id).to be_nil
      end
    end

    context 'when record does not respond to id' do
      it 'returns nil via try' do
        record = Object.new
        override = described_class.new(record: record)
        expect(override.id).to be_nil
      end
    end
  end

  describe '#choices' do
    context 'when record has choices' do
      it 'returns choices wrapped in Array()' do
        record = double('Record', choices: %w[a b c])
        override = described_class.new(record: record)
        expect(override.choices).to eq(%w[a b c])
      end
    end

    context 'when record choices is a hash' do
      it 'converts to an array of pairs' do
        record = double('Record', choices: { 'A' => 1 })
        override = described_class.new(record: record)
        expect(override.choices).to eq([['A', 1]])
      end
    end

    context 'when record is nil' do
      it 'returns an empty array' do
        override = described_class.new(record: nil)
        expect(override.choices).to eq([])
      end
    end

    context 'when record does not respond to choices' do
      it 'returns an empty array via try returning nil' do
        record = Object.new
        override = described_class.new(record: record)
        expect(override.choices).to eq([])
      end
    end
  end
end
