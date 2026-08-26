# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RequesterTimeline::Entities::Document, type: :unit do
  subject(:entity_handler) { described_class.new }

  let(:account) { instance_double(Account, id: 42) }
  let(:agent) { instance_double(User) }
  let(:document) { instance_double(Catalog::RequestedDocument, id: 7) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#display_event_type' do
    it 'returns document_generate' do
      expect(entity_handler.display_event_type).to eq('document_generate')
    end
  end

  describe '#batch_fetch' do
    it 'loads requested documents for the current account indexed by id' do
      relation = instance_double(ActiveRecord::Relation)
      indexed = { 7 => document }

      allow(Catalog::RequestedDocument).to receive(:where)
        .with(id: [7], account_id: 42)
        .and_return(relation)
      allow(relation).to receive(:includes).with(:owner, :attachment).and_return(relation)
      allow(relation).to receive(:index_by).and_return(indexed)

      expect(entity_handler.batch_fetch([7])).to eq(indexed)
    end
  end

  describe '#accessible?' do
    it 'delegates to document.viewable?' do
      allow(document).to receive(:viewable?).with(agent).and_return(true)

      expect(entity_handler.accessible?(agent, document)).to be(true)
    end
  end

  describe '#build_event_data' do
    let(:raw_event) { { timestamp: '1710000005000' } }

    before do
      allow(RequestedDocumentBlueprint).to receive(:render_as_hash)
        .with(document, view: :requester_timeline)
        .and_return(id: 7, active: true, status: { name: 'completed' })
    end

    it 'returns blueprint data with access flags and generated_at' do
      allow(document).to receive(:viewable?).with(agent).and_return(true)

      result = entity_handler.build_event_data(raw_event, document, agent)

      expect(result).to include(
        id: 7,
        active: true,
        status: { name: 'completed' },
        has_access: true,
        deleted: false,
        generated_at: '1710000005000'
      )
    end

    it 'sets has_access false when the agent cannot view the document' do
      allow(document).to receive(:viewable?).with(agent).and_return(false)

      result = entity_handler.build_event_data(raw_event, document, agent)

      expect(result[:has_access]).to be(false)
      expect(result[:deleted]).to be(false)
    end
  end

  describe '#build_deleted_event_data' do
    it 'returns deleted placeholder data from the raw event' do
      raw_event = {
        timestamp: '1710000000000',
        content: {
          associations: {
            attachment: { name: 'deleted_doc.pdf' }
          }
        }
      }

      result = entity_handler.build_deleted_event_data(raw_event)

      expect(result).to eq(
        has_access: false,
        deleted: true,
        attachment: { name: 'deleted_doc.pdf' },
        generated_at: '1710000000000'
      )
    end
  end
end
