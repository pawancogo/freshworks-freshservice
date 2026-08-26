# frozen_string_literal: true

require_relative 'lego_record_store'

module LegoRecordStoreStubs
  def setup_lego_gem_stubs(store = nil)
    setup_lego_entity_stubs(store)
    setup_lego_record_stubs(store)
  end

  private

  def setup_lego_entity_stubs(store = nil)
    allow(Lego::LegoEntity).to receive(:find) do |entity_id, **_options|
      current_store = store || @lego_store
      entity_data = current_store.find_entity(entity_id)

      if entity_data
        build_lego_entity_from_store(entity_data)
      else
        nil
      end
    end

    allow(Lego::LegoEntity).to receive(:fetch) do |entity_id, **_options|
      current_store = store || @lego_store
      entity_data = current_store.find_entity(entity_id)

      if entity_data
        build_lego_entity_from_store(entity_data)
      else
        nil
      end
    end
  end

  def build_lego_entity_from_store(entity_data)
    Lego::LegoEntity.new.tap do |entity|
      entity.id = entity_data[:id] || entity_data[:entity_id]
      entity.name = entity_data[:name]

      fields_array = (entity_data[:fields] || []).map do |field_data|
        build_lego_entity_field_from_store(field_data)
      end
      entity.instance_variable_set(:@fields, fields_array)
      entity.define_singleton_method(:fields) { @fields || [] } unless entity.respond_to?(:fields) && entity.fields.is_a?(Array)
    end
  end

  def setup_lego_record_stubs(store = nil)
    return unless defined?(Lego::LegoRecord)

    allow(Lego::LegoRecord).to receive(:where) do |lego_entity, filter = {}, _options = {}|
      entity_id = lego_entity.is_a?(Integer) ? lego_entity : lego_entity.id
      current_store = store || @lego_store

      records = current_store.query_records(
        entity_id: entity_id,
        conditions: filter
      )

      if records.any?
        build_lego_records_collection(entity_id, records)
      else
        build_empty_lego_records_collection(entity_id)
      end
    end

    allow(Lego::LegoRecord).to receive(:fetch) do |entity_id, display_id, **_options|
      current_store = store || @lego_store
      record = current_store.find_record(
        entity_id: entity_id,
        display_id: display_id
      )

      if record
        build_lego_record_from_store(record)
      else
        nil
      end
    end

    allow(Lego::LegoRecord).to receive(:find) do |entity_id, display_id, **_options|
      current_store = store || @lego_store
      record = current_store.find_record(
        entity_id: entity_id,
        display_id: display_id
      )

      if record
        build_lego_record_from_store(record)
      else
        nil
      end
    end

    allow_any_instance_of(Lego::LegoRecord).to receive(:save) do |record_instance, **_options|
      begin
        current_store = store || @lego_store
        current_store.store_record(
          entity_id: record_instance.entity_id,
          display_id: record_instance.display_id || generate_test_display_id,
          data: record_instance.data || {},
          overwrite: true
        )
        true
      rescue
        false
      end
    end
  end

  def build_lego_record_from_store(record_data)
    Lego::LegoRecord.new.tap do |record|
      record.instance_variable_set(:@entity_id, record_data[:entity_id])
      record.instance_variable_set(:@display_id, record_data[:display_id])
      record.instance_variable_set(:@data, record_data[:data])
      record.instance_variable_set(:@id, record_data[:id])
      record.instance_variable_set(:@version, record_data[:version] || 1)

      define_dynamic_field_accessors(record, record_data[:data])
    end
  end

  def build_lego_records_collection(entity_id, records)
    OpenStruct.new(
      entity_id: entity_id,
      data: records.map { |r| build_lego_record_wrapper(r) }
    )
  end

  def build_empty_lego_records_collection(entity_id)
    OpenStruct.new(
      entity_id: entity_id,
      data: []
    )
  end

  def build_lego_record_wrapper(record_data)
    OpenStruct.new(
      entity_id: record_data[:entity_id],
      display_id: record_data[:display_id],
      data: record_data[:data],
      id: record_data[:id],
      version: record_data[:version] || 1
    )
  end

  def build_lego_entity_field_from_store(field_data)
    if field_data.is_a?(Hash)
      Lego::LegoEntityField.new.tap do |field|
        field.name = field_data[:name] || field_data['name']
        field.type = field_data[:type] || field_data['type']
        field.label = field_data[:label] || field_data['label'] || field.name
        field.deleted = field_data[:deleted] || false
        field.field_options = field_data[:field_options] || field_data['field_options'] || {}
      end
    else
      field_data
    end
  end

  def define_dynamic_field_accessors(object, data_hash)
    return unless data_hash.is_a?(Hash)

    object.define_singleton_method(:data) { data_hash } unless object.respond_to?(:data)
    object.define_singleton_method(:data=) do |new_data|
      data_hash.replace(new_data)
      object.instance_variable_set(:@data, data_hash) if object.instance_variable_defined?(:@data)
      new_data
    end unless object.respond_to?(:data=)

    object.define_singleton_method(:[]) { |key| data_hash[key] || data_hash[key.to_s] || data_hash[key.to_sym] } unless object.respond_to?(:[])
    object.define_singleton_method(:[]=) { |key, value| data_hash[key] = value } unless object.respond_to?(:[]=)
  end

  def generate_test_display_id
    SecureRandom.random_number(100000)
  end
end

RSpec.configure do |config|
  config.include LegoRecordStoreStubs
end
