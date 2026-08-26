# frozen_string_literal: true

require 'rails_helper'

RSpec.describe TaskManagement::CatalogItemMetaSyncWorker, type: :worker do
  subject(:worker) { described_class.new }

  let(:workspace_id)    { 2 }
  let(:catalog_item_id) { 100 }
  let(:mapping_ts)      { '2026-04-20T12:00:00Z' }
  let(:catalog_item) do
    ci = instance_double('Catalog::Item', id: catalog_item_id, workspace_id: workspace_id)
    # Dirty-tracking stubs -- +assign_attributes+ is a sink, +changed?+ is
    # controlled per-example, +save!+ is the write we assert on.
    allow(ci).to receive(:assign_attributes)
    allow(ci).to receive(:save!).and_return(true)
    allow(ci).to receive(:changed?).and_return(true)
    ci
  end
  let(:actor_id) { 3982 }
  let(:base_args) do
    {
      'event'              => described_class::EVENT_CREATE,
      'checklistable_type' => 'catalog_item',
      'checklistable_id'   => catalog_item_id.to_s,
      'mapping_updated_at' => mapping_ts,
      'actor_id'           => actor_id
    }
  end

  let(:workspace) do
    ws = instance_double('Workspace', display_id: workspace_id)
    allow(ws).to receive(:make_current)
    ws
  end
  let(:workspace_cache) { { workspace_id => workspace } }
  let(:account) { instance_double('Account', workspaces_from_cache_by_display_ids: workspace_cache) }

  let(:agent_user) do
    u = instance_double('User', id: actor_id, system_user?: false)
    allow(u).to receive(:make_current)
    u
  end

  before do
    # +Catalog::Item.find_by+ relies on +belongs_to_account+ / ActsAsTenant
    # scoping in prod -- stub the class-level lookup in-spec so we don't have
    # to stand up a real account/shard per example.
    allow(Catalog::Item).to receive(:find_by).with(id: catalog_item_id.to_s).and_return(catalog_item)
    # Sidekiq server middleware sets Account.current in prod; stub here so the
    # worker's workspace-binding step can resolve the account's cache.
    allow(Account).to receive(:current).and_return(account)
    # Default: actor_id resolves to a real agent. Individual examples override
    # when they want the nil / system-user / missing-user branches.
    allow(User).to receive(:find_by).with(id: actor_id).and_return(agent_user)
  end

  describe '.enqueue' do
    it 'delegates to SidekiqWorker.enqueue so account_id / shard are auto-attached' do
      payload = { event: described_class::EVENT_CREATE, checklistable_id: '1' }
      expect(SidekiqWorker).to receive(:enqueue).with(described_class, payload)
      described_class.enqueue(payload)
    end
  end

  describe '#perform' do
    # ------------------------------------------------------------------------
    # create / update -- both stage has_checklist=true + updated_at, neither
    # fetches from task-service.
    # ------------------------------------------------------------------------
    describe 'create / update events' do
      [described_class::EVENT_CREATE, described_class::EVENT_UPDATE].each do |evt|
        context "event = #{evt}" do
          let(:args) { base_args.merge('event' => evt) }

          it 'stages has_checklist=true + updated_at=mapping_ts without touching task-service' do
            expect(::TaskManagement::Service).not_to receive(:fetch_checklist_template_mappings)
            expect(catalog_item).to receive(:assign_attributes).with(has_checklist: true, updated_at: mapping_ts)
            expect(catalog_item).to receive(:save!)
            worker.perform(args)
          end
        end
      end
    end

    # ------------------------------------------------------------------------
    # destroy -- fetch remaining mappings; flag tracks their presence.
    # ------------------------------------------------------------------------
    describe 'destroy event' do
      let(:args) { base_args.merge('event' => described_class::EVENT_DESTROY) }

      it 'stages has_checklist=false when task-service reports no mappings remain' do
        expect(::TaskManagement::Service).to receive(:fetch_checklist_template_mappings).with(
          workspace_id: workspace_id,
          checklistable_type: 'catalog_item',
          checklistable_id: catalog_item_id.to_s
        ).and_return('checklist_template_mappings' => [])
        expect(catalog_item).to receive(:assign_attributes).with(has_checklist: false, updated_at: mapping_ts)
        expect(catalog_item).to receive(:save!)
        worker.perform(args)
      end

      it 'stages has_checklist=true when other mappings still cover the item' do
        allow(::TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(
          'checklist_template_mappings' => [{ 'id' => 1 }]
        )
        expect(catalog_item).to receive(:assign_attributes).with(has_checklist: true, updated_at: mapping_ts)
        expect(catalog_item).to receive(:save!)
        worker.perform(args)
      end

      it 'treats a nil mappings payload as the empty case' do
        allow(::TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(
          'checklist_template_mappings' => nil
        )
        expect(catalog_item).to receive(:assign_attributes).with(hash_including(has_checklist: false))
        worker.perform(args)
      end

      it 'treats a nil response body as the empty case' do
        allow(::TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(nil)
        expect(catalog_item).to receive(:assign_attributes).with(hash_including(has_checklist: false))
        worker.perform(args)
      end

      # This is the only event where "catalog item missing" is an expected
      # state -- the catalog item may have been deleted separately. Bail
      # silently, no task-service call, no assign.
      context 'when the catalog item no longer exists' do
        before do
          allow(Catalog::Item).to receive(:find_by).and_return(nil)
        end

        it 'short-circuits silently without fetching or writing' do
          expect(::TaskManagement::Service).not_to receive(:fetch_checklist_template_mappings)
          expect { worker.perform(args) }.not_to raise_error
        end
      end
    end

    # ------------------------------------------------------------------------
    # Dirty-tracking dedup -- the +save! if changed?+ guard is the idempotency
    # hinge. When a repeat event re-asserts the same +(has_checklist, ts)+
    # tuple that already lives on the row, +changed?+ reports false and the
    # SQL + after_commit fan-out is suppressed.
    # ------------------------------------------------------------------------
    describe 'dirty-tracking dedup' do
      let(:args) { base_args.merge('event' => described_class::EVENT_UPDATE) }

      it 'calls save! when assign_attributes produces a dirty change' do
        allow(catalog_item).to receive(:changed?).and_return(true)
        expect(catalog_item).to receive(:save!)
        worker.perform(args)
      end

      it 'skips save! when assign_attributes is a no-op (idempotent replay)' do
        allow(catalog_item).to receive(:changed?).and_return(false)
        expect(catalog_item).not_to receive(:save!)
        worker.perform(args)
      end
    end

    # ------------------------------------------------------------------------
    # Create / update intentionally do NOT guard against a missing catalog
    # item -- a missing row on those paths is a data/race issue that should
    # surface as a Sidekiq error rather than silently no-op.
    # ------------------------------------------------------------------------
    describe 'catalog item existence guard (create / update)' do
      [described_class::EVENT_CREATE, described_class::EVENT_UPDATE].each do |evt|
        it "raises when the catalog item is missing on #{evt}" do
          allow(Catalog::Item).to receive(:find_by).and_return(nil)
          expect { worker.perform(base_args.merge('event' => evt)) }.to raise_error(NoMethodError)
        end
      end
    end

    # ------------------------------------------------------------------------
    # Workspace.current binding -- Sidekiq middleware rehydrates Account.current
    # but not Workspace.current, so the worker must re-bind it from the catalog
    # item's workspace_id before save!. Otherwise the Catalog::Item after_commit
    # chain (ConfigurationConcern#bulk_remove_configuration) hits
    # +nil.configurations+ and blows up.
    # ------------------------------------------------------------------------
    describe 'workspace context binding' do
      let(:args) { base_args.merge('event' => described_class::EVENT_UPDATE) }

      it 'resolves and binds Workspace.current from the catalog item workspace_id before save!' do
        expect(account).to receive(:workspaces_from_cache_by_display_ids).and_return(workspace_cache)
        expect(workspace).to receive(:make_current).ordered
        expect(catalog_item).to receive(:save!).ordered
        worker.perform(args)
      end

      context 'when the workspace is not in the account cache (archived etc.)' do
        let(:workspace_cache) { {} }

        it 'still saves -- worker does not fail just because Workspace.current is unbound' do
          expect(workspace).not_to receive(:make_current)
          expect(catalog_item).to receive(:save!)
          worker.perform(args)
        end
      end

      context 'when the catalog item has no workspace_id' do
        let(:catalog_item) do
          ci = instance_double('Catalog::Item', id: catalog_item_id, workspace_id: nil)
          allow(ci).to receive(:assign_attributes)
          allow(ci).to receive(:save!).and_return(true)
          allow(ci).to receive(:changed?).and_return(true)
          ci
        end

        it 'does not touch the account workspace cache' do
          expect(account).not_to receive(:workspaces_from_cache_by_display_ids)
          expect(catalog_item).to receive(:save!)
          worker.perform(args)
        end
      end
    end

    # ------------------------------------------------------------------------
    # User.current binding -- +actor_id+ carries the agent who triggered the
    # upstream mutation in task-service. Without binding it here, downstream
    # +updated_by+ stampers (e.g. +InstanceManagement::ConfigurationConcern+)
    # fall back to +Account.current.system_user_from_cache+ and writes come
    # out tagged as "system" instead of the real agent.
    # ------------------------------------------------------------------------
    describe 'user context binding' do
      let(:args) { base_args.merge('event' => described_class::EVENT_UPDATE) }

      it 'binds User.current from actor_id before save! so updated_by reflects the agent' do
        expect(User).to receive(:find_by).with(id: actor_id).and_return(agent_user)
        expect(agent_user).to receive(:make_current).ordered
        expect(catalog_item).to receive(:save!).ordered
        worker.perform(args)
      end

      context 'when actor_id is missing from the args' do
        let(:args) { base_args.merge('event' => described_class::EVENT_UPDATE, 'actor_id' => nil) }

        it 'does not touch User.find_by -- system-user fallback applies downstream' do
          expect(User).not_to receive(:find_by)
          expect(catalog_item).to receive(:save!)
          worker.perform(args)
        end
      end

      context 'when actor_id resolves to the system user' do
        let(:system_user) { instance_double('User', id: actor_id, system_user?: true) }

        it 'does NOT call make_current -- avoids pretending the system user did the work' do
          allow(User).to receive(:find_by).with(id: actor_id).and_return(system_user)
          expect(system_user).not_to receive(:make_current)
          expect(catalog_item).to receive(:save!)
          worker.perform(args)
        end
      end

      context 'when actor_id does not resolve to a user (deleted, cross-tenant, etc.)' do
        it 'silently leaves User.current unbound -- falls back to system on updated_by' do
          allow(User).to receive(:find_by).with(id: actor_id).and_return(nil)
          expect(catalog_item).to receive(:save!)
          expect { worker.perform(args) }.not_to raise_error
        end
      end
    end

    # ------------------------------------------------------------------------
    # Payload guards.
    # ------------------------------------------------------------------------
    describe 'payload guards' do
      it 'returns early when checklistable_id is blank (no DB read)' do
        expect(Catalog::Item).not_to receive(:find_by)
        worker.perform(base_args.merge('checklistable_id' => nil))
      end

      it 'returns early when mapping_updated_at is blank (no dedup key -> no write)' do
        expect(Catalog::Item).not_to receive(:find_by)
        worker.perform(base_args.merge('mapping_updated_at' => nil))
      end
    end
  end
end
