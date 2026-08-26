# frozen_string_literal: true

module Central::Sync::Models
  class CatalogItemFormField < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
      in: {
        id: 'catalog_items'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:catalog_item_id]
    end

    private

    def association
      :catalog_items
    end

    def processed_records_count(entities)
      entities.sum { |entity| entity.flat_fields.count }
    end

    def push_to_central_v2(catalog_item)
      central_options = construct_central_options('catalog_item_form_field')
      choice_central_options = construct_central_options('catalog_item_picklist_value')
      catalog_item.flat_fields.each do |form_field|
        form_field.send(:push_to_central_v2, form_field.collect_properties_v2(central_options))
        form_field.choices.each do |choice|
          choice.fs_parent_field = form_field
          choice.send(:push_to_central_v2, choice.collect_properties_v2(choice_central_options))
        end if form_field.multi_select_dropdown?
      end
    end
  end
end
