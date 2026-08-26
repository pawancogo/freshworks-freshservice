# frozen_string_literal: true

class DerivedFieldSyncWorker < BaseWorker
  sidekiq_options queue: :catalog_item_form, retry: 3

  include Helpdesk::Utils::LocaleMethods

  def perform(args)
    set_current_ws(args)

    @reference_field_id = args[:reference_field_id]
    @reference_form_id = args[:reference_form_id]

    if args[:derived_form_ids]
      sync_specific_items(args[:derived_form_ids])
    else
      sync_derived_fields(@reference_form_id, @reference_field_id)
    end
  end

  private

  def sync_derived_fields(form_id, field_id)
    # Use existing service with callback pattern like destroy_multiple_shared_fields_service
    ServiceCatalog::ServiceObjects::SharedFieldAssociationsService.new({
      field_id: field_id,
      form_id: form_id
    }).modify_field_associations(method(:sync_catalog_item))
  end

  def sync_catalog_item(catalog_item, derived_field_id)
    derived_field = catalog_item.find_field_by(:id, derived_field_id)

    if derived_field&.dependent?
      # to create column for level 3 nested field if not present already.
      ensure_nested_fields_have_columns(derived_field, catalog_item)
    end

    CatalogItemFormserv.new.sync_item_field(catalog_item, derived_field_id)
    Rails.logger.info "DerivedFieldSyncWorker: Synced derived field #{derived_field_id} for catalog item #{catalog_item.id}"
  rescue => e
    Rails.logger.error "DerivedFieldSyncWorker: Failed to sync field #{derived_field_id} for item #{catalog_item.id}: #{e.message}"
  end

  def sync_specific_items(item_ids)
    success_count = 0
    failure_count = 0

    Account.current.catalog_items.where(id: item_ids).find_in_batches(batch_size: 100) do |items|
      items.each do |item|
        if sync_item_derived_field(item)
          success_count += 1
        else
          failure_count += 1
        end
      end
    end

    log_sync_results(success_count, failure_count)
  end

  private

  def sync_item_derived_field(item)
    derived_field = find_derived_field_for_item(item)

    return log_missing_field_warning(item) unless derived_field

    sync_field_and_handle_errors(item, derived_field.id)
  end

  def find_derived_field_for_item(item)
    item.fields.find do |field|
      field.derived &&
      field.reference.present? &&
      field.reference['field_id'] == @reference_field_id
    end
  end

  def sync_field_and_handle_errors(item, derived_field_id)
    CatalogItemFormserv.new.sync_item_field(item, derived_field_id)
    true
  rescue => e
    Rails.logger.error "DerivedFieldSyncWorker: Failed to sync item #{item.id}: #{e.message}"
    false
  end

  def log_missing_field_warning(item)
    Rails.logger.warn "DerivedFieldSyncWorker: Could not find derived field for shared field #{@reference_field_id} in item #{item.id}"
    false
  end

  def log_sync_results(success_count, failure_count)
    Rails.logger.info "DerivedFieldSyncWorker: Synced #{success_count} items, #{failure_count} failures"
  end

  def ensure_nested_fields_have_columns(derived_field, catalog_item)
    return unless derived_field.nested_fields&.any?

    first_nested = derived_field.nested_fields.first
    return if first_nested&.column_name.blank?

    second_nested = first_nested.nested_fields&.first
    return if second_nested&.column_name.present?

    second_nested.update_column_name
    push_nested_field_to_central(second_nested)
    update_catalog_item_version(catalog_item.id)
  end

  def push_nested_field_to_central(nested_field)
    nested_field.central_v2_operation = :create
    nested_field.push_to_central_v2
    nested_field.choices.each do |choice|
      choice.central_v2_operation = :create
      choice.push_to_central_v2
    end
  end

  # Sync catalog item version so formserv does not trigger update_version_with on next read
  # (e.g. request-items show on replica, where UPDATE is not allowed).
  def update_catalog_item_version(catalog_item_id)
    reloaded_catalog_item = Account.current.catalog_items.find(catalog_item_id)
    reloaded_catalog_item.fields
  end
end
