# frozen_string_literal: true

require 'active_record'
# to create pseudo model include this Tableless
module Tableless
  extend ActiveSupport::Concern
  # to override default class methods
  module ClassMethods
    def destroy(*)
      new.destroy
    end

    def destroy_all(*)
      []
    end

    def connection
      @connection ||= DummyAdapter.new(nil)
    end

    def attribute_names
      @attribute_names ||= attribute_types.keys
    end

    def connection_pool(*)
      @connection_pool ||= DummyAdapter.new(nil)
    end

    def _query_by_sql(*)
      []
    end
  end

  def reload(*)
    @attributes = self.class.new.instance_variable_get(:@attributes)
    @new_record = false
    self
  end

  def update(attributes)
    assign_attributes(attributes)
    save
  end

  def destroy
    _run_destroy_callbacks do
      @_trigger_destroy_callback = true
      @destroyed = true
      reload and freeze
    end
  end

  private

  def _create_record
    _run_create_callbacks do
      @new_record = false
      true
    end
  end

  def _update_record(*)
    _run_update_callbacks do
      @_trigger_update_callback = true
      true
    end
  end

  # dummy absract adapter
  class DummyAdapter < ActiveRecord::ConnectionAdapters::AbstractAdapter
    def initialize(*)
      super
      @schema_cache = SchemaCache.new
    end

    attr_reader :schema_cache

    def get_schema_cache(*)
      @schema_cache
    end

    def db_config(*)
      @db_config ||= OpenStruct.new(adapter: :dummy)
    end
  end

  # dummy schema cache
  class SchemaCache
    def columns_hash(_table_name)
      {}
    end

    def columns_hash?(_table_name)
      true
    end

    def data_source_exists?(_table_name)
      false
    end

    def clear_data_source_cache!(_table_name)
      true
    end
  end
end
