# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itam::Building, type: :model do
  let(:buildings_reader) { instance_double(Itam::Services::Cmdb::BuildingsReader) }
  let(:location_ids) { [1, 2, 3] }

  before do
    allow(Itam::Services::Cmdb::BuildingsReader).to receive(:new).and_return(buildings_reader)
  end

  describe 'locations_present?' do
    context 'when location_ids is blank' do
      it 'returns false for nil' do
        expect(described_class.locations_present?(nil)).to be false
      end

      it 'returns false for empty array' do
        expect(described_class.locations_present?([])).to be false
      end
    end

    context 'when location_ids has less than 1000 IDs' do
      it 'returns true when buildings exist (buildings_present is true)' do
        allow(buildings_reader).to receive(:check_locations).with(location_ids).and_return({ 'buildings_present' => true })
        result = described_class.locations_present?(location_ids)
        expect(result).to be true
      end

      it 'returns true when buildings exist (buildings_present is boolean true)' do
        allow(buildings_reader).to receive(:check_locations).with(location_ids).and_return({ 'buildings_present' => true })
        result = described_class.locations_present?(location_ids)
        expect(result).to be true
      end

      it 'returns false when buildings do not exist' do
        allow(buildings_reader).to receive(:check_locations).with(location_ids).and_return({ 'buildings_present' => false })
        result = described_class.locations_present?(location_ids)
        expect(result).to be false
      end

      it 'returns false when response is not a hash' do
        allow(buildings_reader).to receive(:check_locations).with(location_ids).and_return(nil)
        result = described_class.locations_present?(location_ids)
        expect(result).to be false
      end
    end

    context 'when location_ids has more than 1000 IDs' do
      let(:large_location_ids) { (1..1500).to_a }

      it 'returns true if any batch has buildings' do
        allow(buildings_reader).to receive(:check_locations).with((1..1000).to_a).and_return({ 'buildings_present' => false })
        allow(buildings_reader).to receive(:check_locations).with((1001..1500).to_a).and_return({ 'buildings_present' => true })
        result = described_class.locations_present?(large_location_ids)
        expect(result).to be true
      end

      it 'returns true if first batch has buildings and stops checking' do
        allow(buildings_reader).to receive(:check_locations).with((1..1000).to_a).and_return({ 'buildings_present' => true })
        expect(buildings_reader).not_to receive(:check_locations).with((1001..1500).to_a)
        result = described_class.locations_present?(large_location_ids)
        expect(result).to be true
      end

      it 'returns false if all batches return false' do
        allow(buildings_reader).to receive(:check_locations).with((1..1000).to_a).and_return({ 'buildings_present' => false })
        allow(buildings_reader).to receive(:check_locations).with((1001..1500).to_a).and_return({ 'buildings_present' => false })
        result = described_class.locations_present?(large_location_ids)
        expect(result).to be false
      end
    end

    context 'when location_ids has exactly 1000 IDs' do
      let(:exact_1000_ids) { (1..1000).to_a }

      it 'processes as single batch' do
        allow(buildings_reader).to receive(:check_locations).with(exact_1000_ids).and_return({ 'buildings_present' => true })
        result = described_class.locations_present?(exact_1000_ids)
        expect(result).to be true
        expect(buildings_reader).to have_received(:check_locations).once
      end
    end

    context 'when location_ids has more than 2000 IDs' do
      let(:very_large_location_ids) { (1..2500).to_a }

      it 'returns true if any batch has buildings and stops checking' do
        allow(buildings_reader).to receive(:check_locations).with((1..1000).to_a).and_return({ 'buildings_present' => true })
        expect(buildings_reader).not_to receive(:check_locations).with((1001..2000).to_a)
        expect(buildings_reader).not_to receive(:check_locations).with((2001..2500).to_a)
        result = described_class.locations_present?(very_large_location_ids)
        expect(result).to be true
      end

      it 'returns false only if all batches return false' do
        allow(buildings_reader).to receive(:check_locations).with((1..1000).to_a).and_return({ 'buildings_present' => false })
        allow(buildings_reader).to receive(:check_locations).with((1001..2000).to_a).and_return({ 'buildings_present' => false })
        allow(buildings_reader).to receive(:check_locations).with((2001..2500).to_a).and_return({ 'buildings_present' => false })
        result = described_class.locations_present?(very_large_location_ids)
        expect(result).to be false
      end
    end

    context 'when API call fails' do
      it 'returns true on error to prevent accidental deletion' do
        allow(buildings_reader).to receive(:check_locations).and_raise(StandardError, 'API Error')
        expect(Rails.logger).to receive(:error).with(/Error checking buildings for locations/)
        result = described_class.locations_present?(location_ids)
        expect(result).to be true
      end

      it 'logs error details' do
        error_message = 'Connection timeout'
        allow(buildings_reader).to receive(:check_locations).and_raise(StandardError, error_message)
        expect(Rails.logger).to receive(:error).with(
          /Error checking buildings for locations in account \d+: #{error_message}/
        )
        described_class.locations_present?(location_ids)
      end
    end
  end
end
