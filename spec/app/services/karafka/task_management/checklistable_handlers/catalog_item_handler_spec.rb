# frozen_string_literal: true

require 'rails_helper'

# The handler is a thin dispatcher: it enqueues
# +TaskManagement::CatalogItemMetaSyncWorker+ through +.enqueue+ (which
# delegates to +SidekiqWorker.enqueue+ so the account_id / shard is
# auto-attached from the enqueueing thread's Account.current by the Sidekiq
# client middleware). The worker itself is responsible for binding
# +Workspace.current+ / +User.current+ before mutating the catalog item -- the
# handler does not do any context binding.
RSpec.describe Karafka::TaskManagement::ChecklistableHandlers::CatalogItemHandler, type: :unit do
  let(:workspace_id) { 2 }
  let(:catalog_item_id) { 100 }
  let(:mapping_ts) { '2026-04-20T12:00:00Z' }
  let(:actor_id) { 3982 }
  let(:payload) do
    {
      'model_properties' => {
        'checklistable_type' => 'catalog_item',
        'checklistable_id' => catalog_item_id.to_s,
        'workspace_id' => workspace_id,
        'updated_at' => mapping_ts
      },
      'actor' => {
        'id' => actor_id,
        'name' => 'Agent A',
        'type' => 0
      }
    }
  end

  before do
    allow(TaskManagement::CatalogItemMetaSyncWorker).to receive(:enqueue)
  end

  shared_examples 'enqueues the meta sync worker' do |event_name|
    let(:event) { event_name }
    subject(:handler) { described_class.new(event: event, payload: payload) }

    it "enqueues CatalogItemMetaSyncWorker with event=#{event_name} + checklistable + mapping_ts + actor_id" do
      expect(TaskManagement::CatalogItemMetaSyncWorker).to receive(:enqueue).with(
        event:              event_name,
        checklistable_type: 'catalog_item',
        checklistable_id:   catalog_item_id.to_s,
        mapping_updated_at: mapping_ts,
        actor_id:           actor_id
      )
      handler.call
    end

    it 'does NOT leak Account.current or payload workspace_id into the worker args' do
      expect(TaskManagement::CatalogItemMetaSyncWorker).to receive(:enqueue) do |args|
        expect(args).not_to have_key(:account_id)
        expect(args).not_to have_key(:workspace_id)
      end
      handler.call
    end
  end

  describe '#call' do
    it_behaves_like 'enqueues the meta sync worker', 'checklist_template_mapping_create'
    it_behaves_like 'enqueues the meta sync worker', 'checklist_template_mapping_update'
    it_behaves_like 'enqueues the meta sync worker', 'checklist_template_mapping_destroy'

    context 'when the event is unrecognised' do
      subject(:handler) { described_class.new(event: 'some_unrelated_event', payload: payload) }

      it 'does not enqueue the worker (BaseHandler routes only known events)' do
        expect(TaskManagement::CatalogItemMetaSyncWorker).not_to receive(:enqueue)
        handler.call
      end
    end

    context 'when mapping_updated_at is missing from the payload' do
      let(:payload) do
        {
          'model_properties' => {
            'checklistable_type' => 'catalog_item',
            'checklistable_id' => catalog_item_id.to_s,
            'workspace_id' => workspace_id
          }
        }
      end
      subject(:handler) { described_class.new(event: 'checklist_template_mapping_create', payload: payload) }

      it 'still enqueues with mapping_updated_at=nil (worker owns the nil-guard)' do
        expect(TaskManagement::CatalogItemMetaSyncWorker).to receive(:enqueue).with(
          hash_including(mapping_updated_at: nil)
        )
        handler.call
      end
    end

    # actor.id carries the agent who triggered the source mutation in
    # task-service. Passing it to the worker lets the worker bind
    # +User.current+ so +updated_by+ on fan-out writes reflects the agent
    # rather than the system-user fallback.
    context 'when the payload has no actor' do
      let(:payload) do
        {
          'model_properties' => {
            'checklistable_type' => 'catalog_item',
            'checklistable_id' => catalog_item_id.to_s,
            'workspace_id' => workspace_id,
            'updated_at' => mapping_ts
          }
        }
      end
      subject(:handler) { described_class.new(event: 'checklist_template_mapping_create', payload: payload) }

      it 'enqueues with actor_id=nil (worker falls back to system user in-process)' do
        expect(TaskManagement::CatalogItemMetaSyncWorker).to receive(:enqueue).with(
          hash_including(actor_id: nil)
        )
        handler.call
      end
    end

    context 'when checklistable_id is nil in the payload' do
      let(:payload) do
        {
          'model_properties' => {
            'checklistable_type' => 'catalog_item',
            'checklistable_id' => nil,
            'workspace_id' => workspace_id
          }
        }
      end
      subject(:handler) { described_class.new(event: 'checklist_template_mapping_create', payload: payload) }

      it 'still enqueues -- the no-op guard lives in the worker' do
        expect(TaskManagement::CatalogItemMetaSyncWorker).to receive(:enqueue).with(
          hash_including(checklistable_id: nil)
        )
        handler.call
      end
    end
  end
end
