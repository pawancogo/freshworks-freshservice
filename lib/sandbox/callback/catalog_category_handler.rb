# frozen_string_literal: true
class Sandbox::Callback::CatalogCategoryHandler
  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, _field_data = get_callback_hash(data, CATALOG_CATEGORY_MODEL)
  end

  def perform_post_sync_callbacks
    send("execute_post_#{@operation}") if @operation
  end

  def perform_post_transaction_callbacks
    catalog_category = scoper.find_by(id: @import_mapper_info&.dig(CATALOG_CATEGORY_MODEL.to_sym, @id).presence || @id)
    return unless catalog_category
    catalog_category.reload.trigger_sb_callbacks
  end

  private

  def execute_post_added
  end

  def execute_post_modified
  end

  def execute_post_deleted
    # will be implemented when needed
  end

  def scoper
    Account.current.catalog_categories
  end

  def get_catalog_category(args = {})
    id = @id
    id = @import_mapper_info[CATALOG_CATEGORY_MODEL.to_sym][id] if args[:use_mapper]
    scoper.find_by(id: id)
  end
end
