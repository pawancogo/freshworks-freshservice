# frozen_string_literal: true

require "#{ROOT}/components/skill_core/app/validations/skill_core/skillsets/entity_conflict_validator"

RSpec.describe SkillCore::Skillsets::EntityConflictValidator, type: :unit do
  let(:source_skillset) do
    double('SkillCore::Skillset', meta: { sample_ticket_ids: [100, 101] })
  end
  let(:target_skillset) do
    double(
      'SkillCore::Skillset',
      name: 'Target Skillset',
      display_name: 'Target Skillset',
      meta: { sample_ticket_ids: [100, 200] }
    )
  end
  let(:entity_fetcher) { class_double('SkillCore::EntityFetchService').as_stubbed_const }
  let(:ticket100) { double('Ticket', display_id: 100, human_display_id: '#100', subject: 'Ticket 100') }

  before do
    allow(entity_fetcher).to receive(:fetch_tickets).with(display_ids: [100, 101]).and_return([ticket100])
    allow_any_instance_of(Array).to receive(:index_by) do |array, &block|
      result = {}
      array.each { |el| result[block.call(el)] = el }
      result
    end
  end

  describe '#conflicts_for' do
    context 'when no shared ids' do
      before do
        allow(source_skillset).to receive(:meta).and_return({ sample_ticket_ids: [101, 102] })
      end

      it 'returns empty array' do
        validator = described_class.new(source_skillset, entity_fetcher_cls: entity_fetcher)

        result = validator.conflicts_for(target_skillset: target_skillset, meta_key: :sample_ticket_ids)

        expect(result).to eq([])
        expect(entity_fetcher).not_to have_received(:fetch_tickets)
      end
    end

    context 'when source meta has empty array for meta_key' do
      before do
        allow(source_skillset).to receive(:meta).and_return({ sample_ticket_ids: [] })
      end

      it 'returns empty array without fetching' do
        validator = described_class.new(source_skillset, entity_fetcher_cls: entity_fetcher)

        result = validator.conflicts_for(target_skillset: target_skillset, meta_key: :sample_ticket_ids)

        expect(result).to eq([])
        expect(entity_fetcher).not_to have_received(:fetch_tickets)
      end
    end

    context 'when source meta has missing key for meta_key' do
      before do
        allow(source_skillset).to receive(:meta).and_return({})
      end

      it 'returns empty array without fetching' do
        validator = described_class.new(source_skillset, entity_fetcher_cls: entity_fetcher)

        result = validator.conflicts_for(target_skillset: target_skillset, meta_key: :sample_ticket_ids)

        expect(result).to eq([])
        expect(entity_fetcher).not_to have_received(:fetch_tickets)
      end
    end

    context 'when shared ids exist and entities are fetched' do
      it 'returns conflicts for shared sample_ticket_ids', testID: %w[61808641 61808642] do
        validator = described_class.new(source_skillset, entity_fetcher_cls: entity_fetcher)

        result = validator.conflicts_for(target_skillset: target_skillset, meta_key: :sample_ticket_ids)

        expect(result).to include(
          hash_including(
            human_display_id: '#100',
            subject: 'Ticket 100',
            skillset_name: 'Target Skillset'
          )
        )
      end

      it 'does not include entities that could not be fetched' do
        allow(entity_fetcher).to receive(:fetch_tickets).with(display_ids: [100, 101]).and_return([])

        validator = described_class.new(source_skillset, entity_fetcher_cls: entity_fetcher)
        result = validator.conflicts_for(target_skillset: target_skillset, meta_key: :sample_ticket_ids)

        expect(result).to eq([])
      end
    end

    context 'with custom entity_fetcher_cls' do
      let(:custom_fetcher) { class_double('CustomFetcher') }

      before do
        allow(custom_fetcher).to receive(:fetch_tickets).with(display_ids: [100, 101]).and_return([ticket100])
      end

      it 'uses injected entity_fetcher_cls' do
        validator = described_class.new(source_skillset, entity_fetcher_cls: custom_fetcher)

        validator.conflicts_for(target_skillset: target_skillset, meta_key: :sample_ticket_ids)

        expect(custom_fetcher).to have_received(:fetch_tickets).with(display_ids: [100, 101])
      end
    end
  end
end
