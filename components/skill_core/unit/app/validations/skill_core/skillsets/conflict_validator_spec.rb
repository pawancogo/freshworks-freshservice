# frozen_string_literal: true

require "#{ROOT}/components/skill_core/app/validations/skill_core/skillsets/conflict_validator"

class Object
  def blank?
    respond_to?(:empty?) ? empty? : !self
  end
end

RSpec.describe SkillCore::Skillsets::ConflictValidator, type: :unit do
  let(:workspace) { double('Workspace') }
  let(:entity_validator) { double('EntityConflictValidator') }
  let(:entity_validator_cls) { class_double('EntityConflictValidator') }

  let(:skillset) do
    double(
      'Skillset',
      id: skillset_id,
      name: 'Current Skillset',
      meta: meta
    )
  end

  let(:skillset_id) { 1 }

  subject do
    described_class.new(
      context: { skillset: skillset, workspace: workspace },
      entity_conflict_validator_cls: entity_validator_cls
    )
  end

  before do
    allow(entity_validator_cls).to receive(:new).and_return(entity_validator)
    allow_any_instance_of(Array).to receive(:index_with) do |array, &block|
      result = {}
      array.each { |el| result[el] = block.call(el) }
      result
    end
  end

  describe '#valid?' do
    context 'when no conflicting meta keys' do
      let(:meta) { { keywords: [], sample_ticket_ids: [] } }

      it 'returns true' do
        expect(subject.valid?).to be true
      end
    end

    context 'when keyword conflicts exist' do
      let(:meta) { { keywords: %w[a b], sample_ticket_ids: [] } }

      let(:peer) do
        double('PeerSkillset', name: 'Peer1', display_name: 'Peer1', meta: { keywords: %w[b c] })
      end

      before do
        allow(subject).to receive(:peer_skillsets).and_return([peer])
      end

      it 'returns false and builds keyword conflicts' do
        expect(subject.valid?).to be false

        expect(subject.conflicts).to eq(
          keywords: [{ keyword: 'b', skillset_name: 'Peer1' }],
          tickets: []
        )
      end
    end

    context 'when ticket conflicts exist' do
      let(:meta) { { keywords: [], sample_ticket_ids: [1, 2] } }

      let(:peer) do
        double('PeerSkillset', name: 'Peer1', meta: { sample_ticket_ids: [2] })
      end

      before do
        allow(subject).to receive(:peer_skillsets).and_return([peer])
        allow(entity_validator).to receive(:conflicts_for)
          .with(target_skillset: peer, meta_key: :sample_ticket_ids)
          .and_return([{ ticket_id: 2 }])
      end

      it 'returns false and builds ticket conflicts' do
        expect(subject.valid?).to be false

        expect(subject.conflicts).to eq(
          keywords: [],
          tickets: [{ ticket_id: 2 }]
        )
      end
    end

    context 'when no conflicts found' do
      let(:meta) { { keywords: %w[a], sample_ticket_ids: [1] } }

      let(:peer) do
        double('PeerSkillset', name: 'Peer1', meta: { keywords: %w[x], sample_ticket_ids: [2] })
      end

      before do
        allow(subject).to receive(:peer_skillsets).and_return([peer])
        allow(entity_validator).to receive(:conflicts_for).and_return([])
      end

      it 'returns true with empty conflicts' do
        expect(subject.valid?).to be true

        expect(subject.conflicts).to eq(
          keywords: [],
          tickets: []
        )
      end
    end

    context 'when peer meta is blank' do
      let(:meta) { { keywords: %w[a], sample_ticket_ids: [] } }

      let(:peer) do
        double('PeerSkillset', name: 'Peer1', meta: { keywords: [] })
      end

      before do
        allow(subject).to receive(:peer_skillsets).and_return([peer])
      end

      it 'skips blank peer meta' do
        expect(subject.valid?).to be true
      end
    end

    context 'when meta keys are empty (covers any? false branch)' do
      let(:meta) { { keywords: [], sample_ticket_ids: [] } }

      it 'returns empty conflicting_meta_keys' do
        expect(subject.send(:conflicting_meta_keys)).to eq([])
      end
    end

    context 'peer_skillsets scope chain' do
      let(:meta) { { keywords: %w[a], sample_ticket_ids: [] } }

      let(:skillsets_scope) { double }
      let(:latest_scope) { double }
      let(:conflicting_scope) { double }

      before do
        allow(workspace).to receive(:skillsets).and_return(skillsets_scope)
        allow(skillsets_scope).to receive(:latest).and_return(latest_scope)

        allow(latest_scope).to receive(:conflicting_meta)
          .with(keywords: %w[a], sample_ticket_ids: [])
          .and_return(conflicting_scope)
      end

      context 'when skillset id is present' do
        let(:skillset_id) { 10 }

        it 'calls where.not and returns filtered scope' do
          where_chain = double

          expect(conflicting_scope).to receive(:where).and_return(where_chain)
          expect(where_chain).to receive(:not).with(id: 10).and_return([])

          subject.valid?
        end
      end

      context 'when skillset id is nil' do
        let(:skillset_id) { nil }

        it 'returns scope directly without calling where' do
          expect(conflicting_scope).not_to receive(:where)

          # MUST return iterable
          allow(conflicting_scope).to receive(:each_with_object)
            .and_return({ keywords: [], tickets: [] })

          subject.valid?
        end
      end
    end
  end
end
