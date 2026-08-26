# frozen_string_literal: true

require 'set'
require_relative 'permission_registry'
require_relative 'role_validation_error'

module Rbac
  class RoleValidator
    def initialize
      Rbac::PermissionRegistry.ensure_initialized!
    end

    def validate!(permissions, existing_permissions = [])
      granted = normalize_permissions(permissions)
      existing = normalize_permissions(existing_permissions)
      # Get only the new/different permissions
      new_perms = granted - existing
      # Build dependency graph including existing permissions for validation
      edges = build_dependency_graph(new_perms)
      invalid_perms = invalid_permissions_for(new_perms, edges, existing)
      raise Rbac::RoleValidationError.new('Invalid role: dependency rules not satisfied', invalid_perms) unless invalid_perms.empty?
      true
    end

    private

    def schema
      Rbac::PermissionRegistry.schema
    end

    def adjacency
      Rbac::PermissionRegistry.adjacency
    end

    def normalize_permissions(permissions)
      permissions.map(&:to_sym).to_set
    end

    def invalid_permissions_for(granted, edges, existing_permissions = Set.new)
      invalid = []
      granted.each do |perm|
        unless schema.key?(perm)
          invalid << perm
          next
        end
        next unless edges.key?(perm)
        # Check if dependencies exist in either new or existing permissions
        missing = edges[perm].any? { |target| !granted.include?(target) && !existing_permissions.include?(target) }
        invalid << perm if missing
      end
      invalid
    end

    def build_dependency_graph(granted)
      edges = {}
      queue = granted.to_a.dup
      visited = Set.new

      until queue.empty?
        perm = queue.shift
        next if visited.include?(perm)
        visited.add(perm)

        next unless schema.key?(perm)
        targets = adjacency[perm] || []
        edges[perm] = targets
        targets.each do |t|
          queue << t if schema.key?(t) && !visited.include?(t)
        end
      end

      edges
    end
  end
end
