# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SkillCore::Skillsets::PublishService, type: :service do
  setup :activate_authlogic

  let(:account) { @account }
  let(:workspace) { Workspace.current }
  let(:workspace_id) { workspace.display_id }

  let(:reorder_instance) { double('reorder_service_instance') }
  let(:reorder_cls) { double('reorder_service_class') }

  let(:mutable_ws_skillset_config) { { ticket: { migration_completed: false } } }

  let(:skillset_config_row) do
    double('ws_skillset_config_row', config: mutable_ws_skillset_config, update_column: true)
  end

  let(:service) do
    described_class.new(
      options: { workspace: workspace },
      reorder_cls: reorder_cls
    )
  end

  before do
    @account = Account.fetch_by_id(@account.id).make_current
    login_admin
    @account.workspaces.primary_workspace.make_current

    allow(BaseRedis).to receive(:with_lock).and_yield
    allow(FreddyConfigs).to receive(:skillset_training_completed?).and_return(true)
    allow(SidekiqWorker).to receive(:enqueue)
    allow(::Config).to receive(:ws_skillset).with(workspace).and_return(skillset_config_row)
    allow(::Config).to receive(:ws_skillset=)
    allow(reorder_cls).to receive(:new).with(workspace: workspace).and_return(reorder_instance)
    allow(reorder_instance).to receive(:call)
  end

  describe '#lock_key' do
    it 'matches the publish migration redis key for the workspace' do
      expected = ::Redis::RedisKeys::SKILLSET_PUBLISH_MIGRATION_LOCK % {
        account_id: workspace.account_id,
        workspace_id: workspace.display_id
      }
      expect(service.send(:lock_key)).to eq(expected)
      expect(service.send(:lock_key)).to eq(SkillCore::Skillsets::OperationTracker.publish_key(workspace))
    end
  end

  describe '#call' do
    context 'when the publish delegator is invalid' do
      let(:invalid_delegator) do
        double('invalid_publish_delegator', valid?: false, errors: double('delegator_errors', full_messages: ['no']))
      end
      let(:delegator_cls) { double('publish_delegator_class') }

      let(:service) do
        described_class.new(
          options: { workspace: workspace },
          delegator_cls: delegator_cls,
          reorder_cls: reorder_cls
        )
      end

      before do
        allow(delegator_cls).to receive(:new).with(workspace: workspace).and_return(invalid_delegator)
        allow(::Config).to receive(:ws_skillset_config).and_return({ published_exists: false })
      end

      it 'returns false without acquiring a lock or publishing', testID: '61810121' do
        expect(BaseRedis).not_to receive(:with_lock)
        expect(service.call).to be false
        expect(service.response).to eq(invalid_delegator)
      end
    end

    # Day 0: workspace has never published skillsets (Config says published_exists is false).
    # All drafts are promoted to published; default "Others" skillset is inserted if missing.
    context 'initial publish (workspace has not published before)' do
      before do
        allow(::Config).to receive(:ws_skillset_config).with(workspace_id).and_return({ published_exists: false })
      end

      let!(:active_baseline) do
        FactoryBot.create(
          :skillset,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Baseline #{SecureRandom.hex(4)}",
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          state: SkillCore::Skillsets::Constants::STATE[:active],
          is_latest_version: true,
          default: false
        )
      end

      let!(:draft_one) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft one #{SecureRandom.hex(4)}",
          description: 'First draft',
          is_latest_version: true,
          default: false
        )
      end

      let!(:draft_two) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Draft two #{SecureRandom.hex(4)}",
          description: 'Second draft',
          is_latest_version: false,
          default: false
        )
      end

      it 'promotes every draft to published with is_latest_version true', testID: '61810115' do
        expect(service.call).to be true

        [draft_one, draft_two].each do |draft|
          row = SkillCore::Skillset.find(draft.id)
          expect(row).to be_published
          expect(row.is_latest_version).to be true
        end
      end

      it 'creates the default skillset when none exists', testID: '61810120' do
        expect { service.call }.to change { workspace.skillsets.default.count }.from(0).to(1)

        default_row = workspace.skillsets.default.first
        expect(default_row).to be_published
        expect(default_row.default).to be true
        expect(default_row.name).to include(SkillCore::Skillsets::Constants::DEFAULT_SKILLSET_NAME)
      end

      it 'persists publish metadata on the workspace skillset config', testID: '61810139' do
        expect(service.call).to be true
        expect(::Config).to have_received(:ws_skillset=).with(
          hash_including(
            published_exists: true,
            workspace: workspace,
            last_published_at: match(/\A\d{4}-\d{2}-\d{2}T/)
          )
        )
      end

      it 'reorders skillsets and enqueues purge cleanup', testID: %w[61810124 61807333 61807334] do
        expect(reorder_instance).to receive(:call)
        expect(SidekiqWorker).to receive(:enqueue).with(
          ::SkillCore::Skillsets::PurgeWorker,
          { workspace_id: workspace_id, skillset_ids: [] }
        )

        expect(service.call).to be true
      end

      context 'when a default skillset already exists' do
        let!(:existing_default) do
          FactoryBot.create(
            :skillset,
            :default,
            account_id: account.id,
            workspace_id: workspace_id,
            name: "#{SkillCore::Skillsets::Constants::DEFAULT_SKILLSET_NAME}__#{account.id}_#{workspace_id}",
            status: SkillCore::Skillsets::Constants::STATUS[:published],
            state: SkillCore::Skillsets::Constants::STATE[:active],
            is_latest_version: true
          )
        end

        it 'does not create a second default' do
          expect { service.call }.not_to(change { workspace.skillsets.default.count })
        end
      end
    end

    # Day 1+: workspace config marks a prior publish. Drafts with a parent merge into that parent
    # and are removed; orphan drafts (no parent) become published in place.
    context 'subsequent publish (workspace has published before)' do
      before do
        allow(::Config).to receive(:ws_skillset_config).with(workspace_id).and_return({ published_exists: true })
      end

      let!(:active_baseline) do
        FactoryBot.create(
          :skillset,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Baseline #{SecureRandom.hex(4)}",
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          state: SkillCore::Skillsets::Constants::STATE[:active],
          is_latest_version: true,
          default: false
        )
      end

      let!(:parent_skillset) do
        FactoryBot.create(
          :skillset,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Parent #{SecureRandom.hex(4)}",
          description: 'Original parent body',
          meta: { 'keywords' => %w[a], 'sample_ticket_ids' => [1] },
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          state: SkillCore::Skillsets::Constants::STATE[:active],
          is_latest_version: true,
          default: false
        )
      end

      let!(:draft_on_parent) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: account.id,
          workspace_id: workspace_id,
          parent_id: parent_skillset.id,
          name: "Merged name #{SecureRandom.hex(4)}",
          description: 'Merged description',
          meta: { 'keywords' => %w[b], 'sample_ticket_ids' => [2] },
          state: SkillCore::Skillsets::Constants::STATE[:archived],
          is_latest_version: true,
          default: false
        )
      end

      let!(:orphan_draft) do
        FactoryBot.create(
          :skillset,
          :draft,
          account_id: account.id,
          workspace_id: workspace_id,
          parent_id: nil,
          name: "Orphan #{SecureRandom.hex(4)}",
          description: 'Standalone draft',
          is_latest_version: true,
          default: false
        )
      end

      it 'applies parented drafts onto the parent and destroys the draft row', testID: '61810116' do
        draft_id = draft_on_parent.id

        expect(service.call).to be true

        parent_skillset.reload
        expect(parent_skillset.name).to eq(draft_on_parent.name)
        expect(parent_skillset.description).to eq(draft_on_parent.description)
        expect(parent_skillset.meta['keywords']).to eq(%w[b])
        expect(parent_skillset.state).to eq('archived')
        expect(parent_skillset.is_latest_version).to be true
        expect(SkillCore::Skillset.exists?(draft_id)).to be false
      end

      it 'publishes orphan drafts in place', testID: '61810115' do
        expect(service.call).to be true

        orphan_draft.reload
        expect(orphan_draft).to be_published
      end

      it 'still stamps workspace config and runs reorder and purge enqueue', testID: '61810118' do
        expect(service.call).to be true
        expect(::Config).to have_received(:ws_skillset=).with(
          hash_including(
            published_exists: true,
            last_published_at: match(/\A\d{4}-\d{2}-\d{2}T/)
          )
        )
        expect(reorder_instance).to have_received(:call)
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ::SkillCore::Skillsets::PurgeWorker,
          { workspace_id: workspace_id, skillset_ids: [] }
        )
      end

      context 'when published deleted skillsets exist' do
        let!(:deleted_skillset) do
          FactoryBot.create(
            :skillset,
            :deleted,
            account_id: account.id,
            workspace_id: workspace_id,
            name: "Deleted skillset #{SecureRandom.hex(4)}"
          )
        end

        it 'enqueues purge cleanup with those skillset ids', testID: '61810117' do
          expect(service.call).to be true
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ::SkillCore::Skillsets::PurgeWorker,
            hash_including(
              workspace_id: workspace_id,
              skillset_ids: [deleted_skillset.id]
            )
          )
        end
      end
    end

    context 'when the publish lock is already held' do
      before do
        allow(::Config).to receive(:ws_skillset_config).with(workspace_id).and_return({ published_exists: false })
        allow(BaseRedis).to receive(:with_lock).and_raise(BaseRedis::LockAcquiredError.new('taken'))
      end

      let!(:active_baseline) do
        FactoryBot.create(
          :skillset,
          account_id: account.id,
          workspace_id: workspace_id,
          name: "Baseline #{SecureRandom.hex(4)}",
          status: SkillCore::Skillsets::Constants::STATUS[:published],
          state: SkillCore::Skillsets::Constants::STATE[:active],
          is_latest_version: true,
          default: false
        )
      end

      it 'raises LockAcquiredError so callers can handle contention', testID: '61810122' do
        expect { service.call }.to raise_error(BaseRedis::LockAcquiredError, 'taken')
      end
    end
  end
end
