# frozen_string_literal: true

module Rbac
  class PermissionAdjacency
    def self.expand_dependency_target(dep)
      type = dep[:type]
      target = dep[:target]
      return nil unless type && target

      target.to_sym
    end

    def self.compile(schema)
      adjacency = {}

      schema.each do |perm, config|
        deps = config[:dependencies]
        next unless deps.is_a?(Array) && !deps.empty?

        targets = deps.filter_map { |dep| expand_dependency_target(dep) }.uniq
        adjacency[perm] = targets.freeze unless targets.empty?
      end

      adjacency.freeze
    end
  end
end
