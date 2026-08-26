# frozen_string_literal: true

require 'json'
require_relative 'permission_adjacency'

module Rbac
  class PermissionRegistry
    class << self
      attr_reader :schema, :adjacency
      def initialize!(schema_path = AccountConstants::RBAC_PERMISSION_SCHEMA_PATH)
        @schema = load_schema(schema_path)
        @adjacency = Rbac::PermissionAdjacency.compile(@schema)
        @initialized = true
      end
      def initialized?
        @initialized || false
      end
      def ensure_initialized!
        initialize! unless initialized?
      end

      private

      def load_schema(schema_file)
        raw = JSON.parse(File.read(schema_file))
        data = raw.deep_symbolize_keys
        permissions = data[:permissions]
        raise 'Schema missing :permissions root' unless permissions.is_a?(Hash)
        permissions
      end
    end
  end
end
