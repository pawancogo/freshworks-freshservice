# frozen_string_literal: true

module Catalog
  class ItemsBulkDeleteService
    def initialize(ids: nil, items: nil)
      @ids = ids
      @items = (items || Account.current.catalog_items.where(id: ids)).includes(associations)
    end

    def soft_delete_and_enqueue_bg
      return if @items.blank?

      soft_delete
      enqueue_bg
    end

    def hard_delete
      @items.each do |item|
        newrelic_begin_rescue(item_id: item.id) do
          next if requested?(item)
          item.destroy
        end
      end
    end

    private

    def associations
      @ids ? [:category, :requested_items] : [:category]
    end

    def soft_delete
      @items.each do |item|
        item.deleted = true
        item.api_name = nil
        item.save(validate: false)
      end
    end

    def enqueue_bg
      SidekiqWorker.enqueue(Catalog::ItemsBulkDeleteWorker, ids: @items.map(&:id))
    end

    def requested?(item)
      item.requested_items.present?
    end
  end
end
