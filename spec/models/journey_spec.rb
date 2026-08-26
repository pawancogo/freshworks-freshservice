# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Journey, type: :model do
  let(:journey) { Journey.new(id: 1, title: 'Test Journey') }
  let(:user) { double('User', id: 123) }

  describe 'Attributes' do
    it 'has an id attribute' do
      expect(journey.id).to eq(1)
    end

    it 'has a title attribute' do
      expect(journey.title).to eq('Test Journey')
    end
  end

  describe 'Associations' do
    it { is_expected.to have_many(:itil_tasks).dependent(:destroy) }
  end

  describe '.build' do
    def journey_entities_expectation(ids:, endpoint:)
      {
        ids: ids,
        endpoint: endpoint,
        entity_name: 'Journey Requests',
        response_key: 'journey_requests'
      }
    end

    it 'calls ApiHelper.fetch_journey_entities with endpoint :get_journey_request_by_ids' do
      api_response = [{ 'id' => 1, 'title' => 'J1' }]
      expect(Journeys::ApiHelper).to receive(:fetch_journey_entities).with(
        **journey_entities_expectation(ids: '1,2', endpoint: :get_journey_request_by_ids)
      ).and_return(api_response)

      result = described_class.build([1, 2])

      expect(result).to be_an(Array)
      expect(result.size).to eq(1)
      expect(result.first).to be_a(Journey)
      expect(result.first.id).to eq(1)
      expect(result.first.title).to eq('J1')
    end

    it 'converts single id to array and calls fetch_journey_entities with correct endpoint' do
      expect(Journeys::ApiHelper).to receive(:fetch_journey_entities).with(
        **journey_entities_expectation(ids: '99', endpoint: :get_journey_request_by_ids)
      ).and_return([])

      result = described_class.build(99)

      expect(result).to eq([])
    end

    it 'converts nil to empty array and calls fetch_journey_entities with empty ids' do
      expect(Journeys::ApiHelper).to receive(:fetch_journey_entities).with(
        **journey_entities_expectation(ids: '', endpoint: :get_journey_request_by_ids)
      ).and_return([])

      result = described_class.build(nil)

      expect(result).to eq([])
    end

    it 'returns Journey instances built from fetch_journey_entities response' do
      api_response = [{ 'id' => 10, 'title' => 'My Journey' }]
      allow(Journeys::ApiHelper).to receive(:fetch_journey_entities).with(
        **journey_entities_expectation(ids: '1', endpoint: :get_journey_request_by_ids)
      ).and_return(api_response)

      result = described_class.build([1])

      expect(result.map(&:id)).to eq([10])
      expect(result.map(&:title)).to eq(['My Journey'])
    end
  end

  describe '.build_by_display_id' do
    def journey_entities_expectation(ids:, endpoint:)
      {
        ids: ids,
        endpoint: endpoint,
        entity_name: 'Journey Requests',
        response_key: 'journey_requests'
      }
    end

    it 'calls ApiHelper.fetch_journey_entities with endpoint :get_journey_request_by_display_ids' do
      api_response = [{ 'id' => 1, 'title' => 'J1', 'display_id' => 100 }]
      expect(Journeys::ApiHelper).to receive(:fetch_journey_entities).with(
        **journey_entities_expectation(ids: '1,2', endpoint: :get_journey_request_by_display_ids)
      ).and_return(api_response)

      result = described_class.build_by_display_id([1, 2])

      expect(result).to be_an(Array)
      expect(result.size).to eq(1)
      expect(result.first).to be_a(Journey)
      expect(result.first.id).to eq(1)
      expect(result.first.display_id).to eq(100)
    end

    it 'converts single id to array and calls fetch_journey_entities with fetch_by_display_id endpoint' do
      expect(Journeys::ApiHelper).to receive(:fetch_journey_entities).with(
        **journey_entities_expectation(ids: '42', endpoint: :get_journey_request_by_display_ids)
      ).and_return([])

      result = described_class.build_by_display_id(42)

      expect(result).to eq([])
    end

    it 'converts nil to empty array' do
      expect(Journeys::ApiHelper).to receive(:fetch_journey_entities).with(
        **journey_entities_expectation(ids: '', endpoint: :get_journey_request_by_display_ids)
      ).and_return([])

      result = described_class.build_by_display_id(nil)

      expect(result).to eq([])
    end

    it 'returns Journey instances built from fetch_journey_entities response' do
      api_response = [{ 'id' => 5, 'title' => 'By Display', 'display_id' => 200 }]
      allow(Journeys::ApiHelper).to receive(:fetch_journey_entities).with(
        **journey_entities_expectation(ids: '200', endpoint: :get_journey_request_by_display_ids)
      ).and_return(api_response)

      result = described_class.build_by_display_id([200])

      expect(result.map(&:id)).to eq([5])
      expect(result.map(&:display_id)).to eq([200])
    end
  end

  describe 'Additional Methods' do
    describe '#closed?' do
      it 'returns false (placeholder implementation)' do
        expect(journey.closed?).to be false
      end
    end

    describe '#to_liquid' do
      it 'returns a journey drop instance' do
        drop = journey.to_liquid
        expect(drop).to be_an_instance_of(::Journeys::JourneyDrop)
      end

      it 'memoizes the journey drop' do
        drop1 = journey.to_liquid
        drop2 = journey.to_liquid
        expect(drop1).to be(drop2)
      end
    end

    describe '#method_missing' do
      it 'logs an error when an undefined method is called' do
        expect(Rails.logger).to receive(:error).with(/Method missing called for Journey#undefined_method/)
        journey.undefined_method
      end
    end
  end

  describe '#subject' do
    context 'when the journey has a title' do
      let(:journey_with_title) { Journey.new(title: 'My Important Journey') }
      it 'returns the title of the journey' do
        expect(journey_with_title.subject).to eq('My Important Journey')
      end
    end

    context 'when the journey does not have a title' do
      let(:journey_without_title) { Journey.new(title: nil) }
      it 'returns a default string' do
        expect(journey_without_title.subject).to eq('Journey Request')
      end
    end
  end
end
