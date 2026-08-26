# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Catalog::RequestedItemFormulaSyncWorker, type: :worker do
  subject(:worker) { described_class.new }

  include Catalog::ItemHelper

  let(:requested_item_id) { 123 }
  let(:account_id) { 456 }
  let(:retry_count) { 0 }
  let(:args) { { requested_item_id: requested_item_id, account_id: account_id, retry_count: retry_count } }

  let(:requested_item) { instance_double(Catalog::RequestedItem) }
  let(:ext) { instance_double('RequestedItemAdditionalValueExt') }
  let(:item) { instance_double('CatalogItem') }
  let(:adapter) { instance_double(FormService::Formula::Adapters::CatalogItemAdapter) }
  let(:handler) { instance_double(FormService::Formula::FieldHandler) }

  before do
    allow(Catalog::RequestedItem).to receive(:find_by).with(id: requested_item_id).and_return(requested_item)
    allow(requested_item).to receive(:id).and_return(requested_item_id)
    allow(requested_item).to receive(:account_id).and_return(account_id)
    allow(requested_item).to receive(:requested_item_additional_value_ext).and_return(ext)
    allow(requested_item).to receive(:item).and_return(item)
    allow(requested_item).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return({})
    allow(requested_item).to receive(:store_formula_field_value)

    allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).with(item).and_return(adapter)
    allow(FormService::Formula::FieldHandler).to receive(:call).and_return(handler)
    allow(handler).to receive(:retry_formula_sync_after_commit?).and_return(false)

    allow(adapter).to receive(:formula_fields).and_return([])
    allow(ext).to receive(:changed?).and_return(false)
  end

  describe '#perform' do
    context 'when requested item is missing' do
      before do
        allow(Catalog::RequestedItem).to receive(:find_by).with(id: requested_item_id).and_return(nil)
      end

      it 'returns without doing anything' do
        expect(FormService::Formula::Adapters::CatalogItemAdapter).not_to receive(:new)
        expect { worker.perform(args) }.not_to raise_error
      end
    end

    context 'when ext row is missing' do
      before do
        allow(requested_item).to receive(:requested_item_additional_value_ext).and_return(nil)
      end

      it 'returns without doing anything' do
        expect(FormService::Formula::Adapters::CatalogItemAdapter).not_to receive(:new)
        expect { worker.perform(args) }.not_to raise_error
      end
    end

    context 'when handler is nil' do
      before do
        allow(FormService::Formula::FieldHandler).to receive(:call).and_return(nil)
      end

      it 'skips retry and proceeds to store formula field values' do
        expect(SidekiqWorker).not_to receive(:enqueue_at)
        expect { worker.perform(args) }.not_to raise_error
      end
    end

    context 'when evalserv is rate limiting and we can reschedule' do
      let(:retry_count) { 0 }
      let(:retry_at) { Time.zone.at(1_700_000_000) }

      before do
        allow(handler).to receive(:retry_formula_sync_after_commit?).and_return(true)
        allow(handler).to receive(:retry_after_seconds).and_return(11)
        allow(requested_item).to receive(:formula_sync_retry_delay_at).with(11).and_return(retry_at)
      end

      it 'enqueues itself at a later time and returns early' do
        expect(SidekiqWorker).to receive(:enqueue_at).with(
          retry_at,
          described_class,
          requested_item_id: requested_item_id,
          account_id: account_id,
          retry_count: retry_count + 1
        )
        expect(ext).not_to receive(:save!)
        worker.perform(args)
      end
    end

    context 'when evalserv is rate limiting and retries are exhausted' do
      let(:retry_count) { described_class::MAX_RETRY_WORKER_COUNT }

      before do
        allow(handler).to receive(:retry_formula_sync_after_commit?).and_return(true)
      end

      it 'raises so Sidekiq can retry based on its own mechanism' do
        expect { worker.perform(args) }.to raise_error(
          StandardError,
          "Evalserv bulk evaluate rate limited for account_id= #{account_id} requested_item_id=#{requested_item_id} retry_count=#{retry_count}"
        )
      end
    end

    context 'when formulas are computed and ext has changes' do
      let(:formula_field) { instance_double('FormulaField', name: 'f1') }
      let(:attributes) { { 'f1' => 10, 'nf1' => 99 } }
      let(:formula_changes) { { 'f1' => [nil, 10] } }

      before do
        allow(requested_item).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return(attributes)
        allow(FormService::Formula::FieldHandler).to receive(:call).with(adapter: adapter, attributes: attributes).and_return(handler)

        allow(adapter).to receive(:formula_fields).and_return([formula_field])

        allow(ext).to receive(:changed?).and_return(true)
        allow(ext).to receive(:save!)
        allow(requested_item).to receive(:construct_formula_model_changes).with(ext).and_return(formula_changes)
        allow(requested_item).to receive(:sync_with_central)
      end

      it 'stores formula values, persists ext, syncs formula changes to central, and enqueues workflow' do
        expect(requested_item).to receive(:store_formula_field_value).with(ext, formula_field, 10)
        expect(ext).to receive(:save!)
        expect(requested_item).to receive(:sync_with_central).with(formula_changes.merge(custom_fields: formula_changes))
        expect(requested_item).to receive(:enqueue_workflow_after_formula_sync).with(formula_changes)
        worker.perform(args)
      end
    end

    context 'when ext has no changes' do
      let(:attributes) { { 'f1' => 10 } }
      let(:formula_field) { instance_double('FormulaField', name: 'f1') }

      before do
        allow(requested_item).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return(attributes)
        allow(adapter).to receive(:formula_fields).and_return([formula_field])
      end

      it 'does not persist or sync' do
        expect(ext).not_to receive(:save!)
        expect(requested_item).not_to receive(:construct_formula_model_changes)
        expect(requested_item).not_to receive(:sync_with_central)
        worker.perform(args)
      end
    end

    context 'when formula changes are blank' do
      let(:attributes) { { 'f1' => 10 } }
      let(:formula_field) { instance_double('FormulaField', name: 'f1') }

      before do
        allow(requested_item).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return(attributes)
        allow(adapter).to receive(:formula_fields).and_return([formula_field])
        allow(ext).to receive(:changed?).and_return(true)
        allow(ext).to receive(:save!)
        allow(requested_item).to receive(:construct_formula_model_changes).with(ext).and_return({})
      end

      it 'persists ext but does not sync' do
        expect(ext).to receive(:save!)
        expect(requested_item).not_to receive(:sync_with_central)
        worker.perform(args)
      end
    end

    context 'when run end-to-end (no stubs) with real records' do
      before do
        allow(Catalog::RequestedItem).to receive(:find_by).and_call_original
        allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).and_call_original
        allow(FormService::Formula::FieldHandler).to receive(:call).and_call_original
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
      end

      it 'computes and persists the formula value' do
        enable_default_feature(:formula_attachment_fields)
        Account.current.enable_support_v2
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        category = create_service_category
        catalog_item = create_service_item(category.id)
        formula_field = get_field(
          type: :custom_text,
          formula: true,
          expression: "concat('Item: ', '{{name}}')",
          label: 'Formula Field'
        )
        catalog_item.fields = [formula_field]
        catalog_item.save!
        catalog_item.reload
        formula_field_obj = catalog_item.flat_fields.find(&:formula_field?)
        expect(formula_field_obj).to be_present
        service_request = create_service_request(requester_id: @account.users.first.id)
        requested_item = create_catalog_requested_item(service_request.id, catalog_item.id, 1)
        ext = Catalog::RequestedItemAdditionalValueExt.create!(
          account_id: @account.id,
          requested_item: requested_item,
          formulas: {}
        )
        expect(ext.formulas).to eq({})
        worker.perform(requested_item_id: requested_item.id, account_id: @account.id, retry_count: 0)
        ext.reload
        expect(ext.formulas[formula_field_obj.column_name]).to eq("Item: #{catalog_item.name}")
      ensure
        disable_default_feature(:formula_attachment_fields)
        Account.current.disable_support_v2
      end

      # Covers Catalog::RequestedItem#enqueue_workflow_after_formula_sync (called from worker after ext.save! + sync)
      it 'enqueues Workflow::ProcessExecution with requested_item_field event after formula sync' do
        enable_default_feature(:formula_attachment_fields)
        Account.current.enable_support_v2
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(Account.current).to receive(:workflow_feature_enabled?).and_return(true)
        category = create_service_category
        catalog_item = create_service_item(category.id)
        formula_field = get_field(
          type: :custom_text,
          formula: true,
          expression: "concat('Item: ', '{{name}}')",
          label: 'Formula Field'
        )
        catalog_item.fields = [formula_field]
        catalog_item.save!
        catalog_item.reload
        formula_field_obj = catalog_item.flat_fields.find(&:formula_field?)
        expect(formula_field_obj).to be_present
        user = Account.current.users.first
        service_request = create_service_request(requester_id: user.id)
        requested_item = create_catalog_requested_item(service_request.id, catalog_item.id, 1)
        Catalog::RequestedItemAdditionalValueExt.create!(
          account_id: @account.id,
          requested_item: requested_item,
          formulas: {}
        )
        expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(
          Workflow::ProcessExecution,
          hash_including(
            mod_class: 'Helpdesk::Ticket',
            mod_id: requested_item.service_request_id,
            account_id: Account.current.id,
            user_id: user.id,
            current_events: hash_including(requested_item_field: 'update')
          )
        )
        worker.perform(
          requested_item_id: requested_item.id,
          account_id: @account.id,
          retry_count: 0,
          current_user_id: user.id
        )
      ensure
        User.reset_current_user
        disable_default_feature(:formula_attachment_fields)
        Account.current.disable_support_v2
      end
    end
  end

  describe 'sidekiq configuration' do
    it 'uses correct queue' do
      expect(described_class.sidekiq_options['queue']).to eq(:catalog_item_sync)
    end

    it 'has retry set to 0' do
      expect(described_class.sidekiq_options['retry']).to eq(0)
    end

    it 'inherits from BaseWorker' do
      expect(described_class.superclass).to eq(BaseWorker)
    end
  end
end
