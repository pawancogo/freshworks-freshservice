# frozen_string_literal: true

module Sandbox
  module Helper
    module CatalogItemPostMigrationHelper
      include Sandbox::Constants
      include Sandbox::Utils

      def migrate_catalog_additional_item(import_mapper_info, diff_data)
        added_additional_catalog_items = diff_data.try(:[], CATALOG_ADDITIONAL_ITEM_SYMBOL).try(:[], OPERATION_ADDED) || {}
        added_additional_catalog_items.each do |additional_item_file_id, additional_item_hash|
          begin
            migrate_additional_item(import_mapper_info, additional_item_file_id, additional_item_hash)
          rescue => e
            Rails.logger.info("Catalog Item Post Migration Exception: #{e.inspect} additional_item: #{additional_item_file_id} additional_item_hash: #{additional_item_hash}\n Backtrace: #{e.backtrace}")
          end
        end
      end

      private

      def migrate_additional_item(import_mapper_info, additional_item_file_id, additional_item_hash)
        new_catalog_item_pk = import_mapper_info.try(:[], CATALOG_ITEM_MODEL_SYM).try(:[], additional_item_hash[:additional_item_id])
        return if new_catalog_item_pk.blank?
        additional_item_old_pk = get_id_from_file(additional_item_file_id.to_s)
        new_additional_item_pk = import_mapper_info.try(:[], CATALOG_ADDITIONAL_ITEM_MODEL.to_sym).try(:[], additional_item_old_pk)
        additional_item = Account.current.catalog_additional_item_mappings.find_by(id: new_additional_item_pk)
        return if additional_item.blank? || additional_item.additional_item_id.eql?(new_catalog_item_pk)
        additional_item.update_columns(additional_item_id: new_catalog_item_pk)
      end
    end
  end
end
