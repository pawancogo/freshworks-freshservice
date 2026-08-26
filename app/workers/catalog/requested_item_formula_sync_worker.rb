# frozen_string_literal: true
module Catalog
  # Recomputes and persists formula values for a single RequestedItem.
  #
  # Intended for retrying when evalserv bulk-evaluate is rate limited (429) during create/update.
  class RequestedItemFormulaSyncWorker < BaseWorker
    sidekiq_options queue: :catalog_item_sync, retry: 0

    MAX_RETRY_WORKER_COUNT = 3

    def perform(args = {})
      set_current_user(args)
      Rails.logger.info "RequestedItemFormulaSyncWorker started for Account : #{Account.current.id} args: #{args.inspect}"
      requested_item_id = args[:requested_item_id]
      requested_item = Catalog::RequestedItem.find_by(id: requested_item_id)
      return unless requested_item
      ext = requested_item.requested_item_additional_value_ext
      return unless ext
      attributes = requested_item.custom_fields_hash(strip_id: false, raw_lookup: true) || {}
      adapter = FormService::Formula::Adapters::CatalogItemAdapter.new(requested_item.item)
      handler = FormService::Formula::FieldHandler.call(adapter: adapter, attributes: attributes)
      # If evalserv is still rate-limiting, reschedule using Retry-After (with jitter) when possible.
      retry_formula_sync(handler, requested_item, args) and return if handler&.retry_formula_sync_after_commit?
      store_formula_field_values(adapter, requested_item, ext, attributes)
    end

    private

    def retry_formula_sync(handler, requested_item, args)
      retry_count = args[:retry_count].to_i
      account_id = requested_item.account_id
      requested_item_id = requested_item.id
      if retry_count < MAX_RETRY_WORKER_COUNT
        retry_at = requested_item.formula_sync_retry_delay_at(handler.retry_after_seconds)
        Rails.logger.info "RequestedItemFormulaSyncWorker enqueuing retry for Account : #{Account.current.id} requested_item_id=#{requested_item.id} retry_count=#{retry_count} retry_at=#{retry_at}"
        SidekiqWorker.enqueue_at(
          retry_at, self.class,
          requested_item_id: requested_item_id,
          account_id: account_id,
          retry_count: retry_count + 1
        )
        return
      end
      Rails.logger.info "[Formula Sync] :: [#{Account.current.id}] :: [#{requested_item.id}] :: [#{retry_count}] :: [RequestedItemFormulaSyncWorker] :: [raising error]"
      # Fall back to Sidekiq retry if we've exhausted our own scheduled retries.
      raise StandardError, "Evalserv bulk evaluate rate limited for account_id= #{account_id} requested_item_id=#{requested_item_id} retry_count=#{retry_count}"
    end

    def store_formula_field_values(adapter, requested_item, ext, attributes)
      adapter.formula_fields.each do |field|
        value = attributes[field.name]
        requested_item.store_formula_field_value(ext, field, value)
      end
      return unless ext.changed?
      Rails.logger.info "RequestedItemFormulaSyncWorker saving ext for Account : #{Account.current.id} requested_item_id=#{requested_item.id}"
      ext.save!
      formula_changes = requested_item.construct_formula_model_changes(ext)
      return if formula_changes.blank?
      requested_item.sync_with_central(formula_changes.merge(custom_fields: formula_changes))
      requested_item.enqueue_workflow_after_formula_sync(formula_changes)
    end
  end
end
