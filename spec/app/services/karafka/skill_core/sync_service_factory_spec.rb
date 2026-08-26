# frozen_string_literal: true

require 'rails_helper'
require 'karafka/skill_core/sync_service_factory'

describe Karafka::SkillCore::SyncServiceFactory, type: :service do
  describe '.build' do
    let(:event) { 'skill_create' }
    let(:payload) { { 'ticket_id' => 1, 'entities' => ['entity1'], 'intent' => 'intent1' } }

    it 'instantiates SetTicketSkillService with correct parameters' do
      expect(Karafka::SkillCore::SetTicketSkillService).to receive(:new).with(event: event, payload: payload)
      described_class.build(event: event, payload: payload)
    end
  end
end
