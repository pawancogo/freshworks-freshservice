# frozen_string_literal: true

require_relative 'lego_record_store'
require_relative 'lego_record_store_stubs'

module LegoRecordStoreHelper
  include LegoRecordStoreStubs

  def create_lego_store(local: false)
    if local
      LegoRecordStore.new.enable_local!
    else
      LegoRecordStore.new.tap(&:enable!)
    end
  end

  def lego_store
    @lego_store || LegoRecordStore.current || begin
      store = create_lego_store
      LegoRecordStore.current = store
      store
    end
  end

  def setup_lego_stubs(store = nil)
    store ||= lego_store
    setup_lego_gem_stubs(store)
  end
  def store_entity(entity_id:, name:, fields: [], **attributes)
    lego_store.store_entity(
      entity_id: entity_id,
      name: name,
      fields: fields,
      **attributes
    )
  end

  def store_record(entity_id:, display_id:, data: {}, **attributes)
    lego_store.store_record(
      entity_id: entity_id,
      display_id: display_id,
      data: data,
      **attributes
    )
  end

  def find_entity(entity_id, raise_error: false)
    lego_store.find_entity(entity_id, raise_error: raise_error)
  end

  def find_record(entity_id:, display_id:, raise_error: false)
    lego_store.find_record(
      entity_id: entity_id,
      display_id: display_id,
      raise_error: raise_error
    )
  end

  def query_records(entity_id:, conditions: {})
    lego_store.query_records(entity_id: entity_id, conditions: conditions)
  end
  def build_text_field(name, **options)
    lego_store.build_text_field(name, **options)
  end

  def build_number_field(name, **options)
    lego_store.build_number_field(name, **options)
  end

  def build_date_field(name, **options)
    lego_store.build_date_field(name, **options)
  end

  def build_dropdown_field(name, choices:, **options)
    lego_store.build_dropdown_field(name, choices: choices, **options)
  end

  def build_lookup_field(name, source_type:, **options)
    lego_store.build_lookup_field(name, source_type: source_type, **options)
  end

  def build_nested_field(name, parent_choices:, child_fields:, **options)
    lego_store.build_nested_field(name, parent_choices: parent_choices, child_fields: child_fields, **options)
  end

  def build_entity_with_meta_fields(entity_id:, name:, custom_fields: [], **options)
    lego_store.build_entity_with_meta_fields(entity_id: entity_id, name: name, custom_fields: custom_fields, **options)
  end

  def build_record(entity_id:, display_id:, data: {}, **options)
    lego_store.build_record(entity_id: entity_id, display_id: display_id, data: data, **options)
  end

  def bulk_build_records(entity_id:, records: [])
    lego_store.bulk_build_records(entity_id: entity_id, records: records)
  end
end
