# frozen_string_literal: true

require "#{ROOT}/components/skill_core/app/services/skill_core/skillsets/conflict_resolver"

RSpec.describe SkillCore::Skillsets::ConflictResolver, type: :unit do
  let(:skillsets_relation) { double('Workspace::Skillsets') }
  let(:workspace) { double('conflict_resolver_workspace', skillsets: skillsets_relation) }
  let(:conflicting_meta_scope) { double('ConflictingMetaScope') }
  let(:where_chain) { double('WhereChain') }
  let(:draft_creator_cls) { class_double('SkillCore::Skillsets::CreateDraftFromPublished') }
  let(:draft_creator_instance) { instance_double('SkillCore::Skillsets::CreateDraftFromPublished', call: true) }
  let(:logger_cls) { class_double('TaggedLogWriter') }

  let(:skillset) do
    double(
      'SkillCore::Skillset',
      id: 1,
      workspace: workspace,
      meta: { keywords: %w[dup], sample_ticket_ids: [10] },
      draft?: false
    )
  end

  before do
    stub_const(
      'SkillCore::Skillsets::ConflictResolver::CONFLICT_KEYS',
      %i[keywords sample_ticket_ids]
    )
    allow(skillset).to receive(:workspace).and_return(workspace)
    allow(draft_creator_cls).to receive(:new).and_return(draft_creator_instance)
    allow_any_instance_of(Array).to receive(:index_with) do |array, &block|
      result = {}
      array.each { |el| result[el] = block.call(el) }
      result
    end
  end

  def stub_conflicting_meta_on_latest
    latest_scope = double('Workspace::Skillsets::Latest')
    allow(skillsets_relation).to receive(:latest).and_return(latest_scope)
    allow(latest_scope).to receive(:conflicting_meta).with(
      keywords: skillset.meta[:keywords],
      sample_ticket_ids: skillset.meta[:sample_ticket_ids]
    ).and_return(conflicting_meta_scope)
  end

  def stub_conflicting_peers(peers)
    stub_conflicting_meta_on_latest
    allow(conflicting_meta_scope).to receive(:where).and_return(where_chain)
    allow(where_chain).to receive(:not).with(id: skillset.id).and_return(peers)
  end

  describe '#call' do
    context 'when conflict keys are empty' do
      let(:skillset) do
        double('SkillCore::Skillset', id: 1, workspace: workspace, meta: { keywords: [], sample_ticket_ids: [] })
      end

      before { allow(skillset).to receive(:workspace).and_return(workspace) }

      it 'returns nil without querying peers or creating drafts' do
        expect(skillsets_relation).not_to receive(:latest)

        resolver = described_class.new(skillset: skillset, draft_creator_cls: draft_creator_cls, logger_cls: logger_cls)

        expect(resolver.call).to be_nil
        expect(draft_creator_cls).not_to have_received(:new)
      end
    end

    context 'when there are no conflicting peers' do
      before { stub_conflicting_peers([]) }

      it 'returns [] without invoking draft creation (each returns the peer collection)' do
        resolver = described_class.new(skillset: skillset, draft_creator_cls: draft_creator_cls, logger_cls: logger_cls)

        expect(resolver.call).to eq([])
        expect(draft_creator_cls).not_to have_received(:new)
      end
    end

    context 'when a published peer overlaps and meta changes (stored canonical keywords)' do
      let(:peer) do
        double(
          'SkillCore::Skillset',
          meta: { keywords: %w[keep dup], sample_ticket_ids: [10, 20] },
          draft?: false
        )
      end

      before { stub_conflicting_peers([peer]) }

      it 'calls CreateDraftFromPublished with overlapping values removed from peer meta', testID: %w[61808663 61808668 61808669] do
        resolver = described_class.new(skillset: skillset, draft_creator_cls: draft_creator_cls, logger_cls: logger_cls)

        resolver.call

        expect(draft_creator_cls).to have_received(:new).with(
          published_skillset: peer,
          params: {
            meta: {
              keywords: %w[keep],
              sample_ticket_ids: [20]
            }
          }
        )
        expect(draft_creator_instance).to have_received(:call)
      end
    end

    context 'when a draft peer overlaps (stored canonical keywords)' do
      let(:peer) do
        double(
          'SkillCore::Skillset',
          meta: { keywords: %w[y dup], sample_ticket_ids: [2, 10] },
          draft?: true
        )
      end

      before { stub_conflicting_peers([peer]) }

      it 'updates the draft in place after subtracting source meta from peer meta', testID: %w[61808663 61808668 61808669] do
        expect(peer).to receive(:update!).with(
          meta: {
            keywords: %w[y],
            sample_ticket_ids: [2]
          }
        )

        resolver = described_class.new(skillset: skillset, draft_creator_cls: draft_creator_cls, logger_cls: logger_cls)
        resolver.call

        expect(draft_creator_cls).not_to have_received(:new)
      end
    end

    context 'when subtracting source meta leaves peer meta unchanged' do
      let(:peer) do
        double(
          'SkillCore::Skillset',
          meta: { keywords: %w[peer-only], sample_ticket_ids: [7] },
          draft?: true
        )
      end
      let(:skillset) do
        double(
          'SkillCore::Skillset',
          id: 1,
          workspace: workspace,
          meta: { keywords: %w[source-only], sample_ticket_ids: [8] },
          draft?: false
        )
      end

      before do
        allow(skillset).to receive(:workspace).and_return(workspace)
        stub_conflicting_peers([peer])
      end

      it 'calls update! on the draft with peer meta unchanged after subtracting non-overlapping source values' do
        expect(peer).to receive(:update!).with(
          meta: {
            keywords: %w[peer-only],
            sample_ticket_ids: [7]
          }
        )

        resolver = described_class.new(skillset: skillset, draft_creator_cls: draft_creator_cls, logger_cls: logger_cls)
        resolver.call
      end
    end

    context 'when skillset has no id (stored lowercase keywords)' do
      let(:latest_scope) { double('Workspace::Skillsets::Latest') }
      let(:skillset) do
        double(
          'SkillCore::Skillset',
          id: nil,
          workspace: workspace,
          meta: { keywords: %w[overlap], sample_ticket_ids: [] },
          draft?: false
        )
      end
      let(:peer) do
        double(
          'SkillCore::Skillset',
          meta: { keywords: %w[overlap], sample_ticket_ids: [] },
          draft?: false
        )
      end

      before do
        allow(skillset).to receive(:workspace).and_return(workspace)
        allow(skillsets_relation).to receive(:latest).and_return(latest_scope)
        allow(latest_scope).to receive(:conflicting_meta).with(
          keywords: %w[overlap],
          sample_ticket_ids: []
        ).and_return([peer])
      end

      it 'resolves peers without where.not and creates a draft from published', testID: %w[61808662 61808668 61808669] do
        resolver = described_class.new(skillset: skillset, draft_creator_cls: draft_creator_cls, logger_cls: logger_cls)

        resolver.call

        expect(skillsets_relation).to have_received(:latest)
        expect(latest_scope).to have_received(:conflicting_meta).with(
          keywords: %w[overlap],
          sample_ticket_ids: []
        )
        expect(draft_creator_cls).to have_received(:new).with(
          published_skillset: peer,
          params: { meta: { keywords: [], sample_ticket_ids: [] } }
        )
      end
    end

    context 'when update! raises' do
      let(:peer) do
        double(
          'SkillCore::Skillset',
          meta: { keywords: %w[dup], sample_ticket_ids: [] },
          draft?: true
        )
      end

      before do
        stub_conflicting_peers([peer])
        allow(peer).to receive(:update!).and_raise(StandardError, 'update failed')
        allow(logger_cls).to receive(:error)
      end

      it 'logs and re-raises' do
        resolver = described_class.new(skillset: skillset, draft_creator_cls: draft_creator_cls, logger_cls: logger_cls)

        expect { resolver.call }.to raise_error(StandardError, 'update failed')
        expect(logger_cls).to have_received(:error).with(
          hash_including(
            tag: 'SkillsetCallbacks',
            msg: a_string_matching(/Error while resolving skillset conflicts/)
          )
        )
      end
    end
  end
end
