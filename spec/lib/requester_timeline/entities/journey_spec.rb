# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RequesterTimeline::Entities::Journey, type: :unit do
  subject(:entity_handler) { described_class.new }

  let(:agent) { instance_double(User) }
  let(:journey) do
    instance_double(
      ::Journey,
      display_id: 50,
      privileges: ['VIEW_JOURNEY_REQUESTS'],
      journey_type: { 'journey_type_id' => 1, 'journey_type_name' => 'Onboarding' }
    )
  end

  describe '#display_event_type' do
    it 'returns journey_create' do
      expect(entity_handler.display_event_type).to eq('journey_create')
    end
  end

  describe '#batch_fetch' do
    it 'returns an empty hash when the journeys API response is blank' do
      allow(::Journeys::ApiHelper).to receive(:fetch_data)
        .with(:get_journey_request_by_display_ids_with_permissions, { ids: '50' })
        .and_return(nil)

      expect(entity_handler.batch_fetch([50])).to eq({})
    end

    it 'indexes journeys by display_id and maps journey types' do
      allow(::Journeys::ApiHelper).to receive(:fetch_data)
        .with(:get_journey_request_by_display_ids_with_permissions, { ids: '50' })
        .and_return(
          'journey_requests' => [
            {
              'display_id' => 50,
              'title' => 'Onboarding journey',
              'journey_type_id' => 1,
              'privileges' => ['VIEW_JOURNEY_REQUESTS']
            }
          ],
          'journey_types' => [
            { 'journey_type_id' => 1, 'journey_type_name' => 'Onboarding' }
          ]
        )

      result = entity_handler.batch_fetch([50])

      expect(result.keys).to eq([50])
      expect(result[50]).to be_a(::Journey)
      expect(result[50].journey_type).to eq('journey_type_id' => 1, 'journey_type_name' => 'Onboarding')
    end

    it 'returns journeys without journey_type when journey_types are blank' do
      allow(::Journeys::ApiHelper).to receive(:fetch_data)
        .with(:get_journey_request_by_display_ids_with_permissions, { ids: '50' })
        .and_return(
          'journey_requests' => [
            {
              'display_id' => 50,
              'title' => 'Journey without type metadata',
              'journey_type_id' => 1,
              'privileges' => ['VIEW_JOURNEY_REQUESTS']
            }
          ],
          'journey_types' => []
        )

      result = entity_handler.batch_fetch([50])

      expect(result[50].journey_type).to be_nil
    end
  end

  describe '#accessible?' do
    it 'returns true when journey privileges include VIEW_JOURNEY_REQUESTS' do
      expect(entity_handler.accessible?(agent, journey)).to be(true)
    end

    it 'returns false when journey privileges omit VIEW_JOURNEY_REQUESTS' do
      restricted_journey = instance_double(::Journey, privileges: [])

      expect(entity_handler.accessible?(agent, restricted_journey)).to be(false)
    end
  end

  describe '#build_event_data' do
    before do
      allow(::Journey::JourneyBlueprint).to receive(:render_as_hash)
        .with(journey, view: :requester_timeline)
        .and_return(display_id: 50, title: 'Onboarding journey')
    end

    it 'returns blueprint data with access flags' do
      result = entity_handler.build_event_data({}, journey, agent)

      expect(result).to include(
        display_id: 50,
        title: 'Onboarding journey',
        has_access: true,
        deleted: false,
        journey_type: { 'journey_type_id' => 1, 'journey_type_name' => 'Onboarding' }
      )
    end

    it 'sets has_access false when the agent cannot view the journey' do
      restricted_journey = instance_double(
        ::Journey,
        privileges: [],
        journey_type: nil
      )
      allow(::Journey::JourneyBlueprint).to receive(:render_as_hash)
        .with(restricted_journey, view: :requester_timeline)
        .and_return(display_id: 51, title: 'Restricted journey')

      result = entity_handler.build_event_data({}, restricted_journey, agent)

      expect(result[:has_access]).to be(false)
      expect(result[:deleted]).to be(false)
    end
  end

  describe '#build_deleted_event_data' do
    it 'returns deleted placeholder data from the raw event' do
      raw_event = {
        content: {
          properties: {
            display_id: 99_999,
            human_display_id: 'JNY-999999'
          }
        }
      }

      result = entity_handler.build_deleted_event_data(raw_event)

      expect(result).to eq(
        display_id: 99_999,
        human_display_id: 'JNY-999999',
        has_access: false,
        deleted: true
      )
    end
  end
end
