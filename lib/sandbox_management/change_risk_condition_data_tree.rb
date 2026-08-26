# frozen_string_literal: true

module SandboxManagement
  module ChangeRiskConditionDataTree
    class << self
      def walk!(node, &block)
        return node unless node.is_a?(Hash)
        raise ArgumentError, 'block required' unless block

        tree = node.deep_symbolize_keys
        %i[all any].each do |key|
          children = tree[key]
          next unless children.is_a?(Array)

          tree[key] = children.map { |entry| process_entry(entry, &block) }
        end
        tree
      end

      private

      def process_entry(entry, &block)
        return entry unless entry.is_a?(Hash)

        child = entry.deep_symbolize_keys
        if nested_group?(child)
          walk!(child, &block)
        else
          yield(child)
          child
        end
      end

      def nested_group?(hash)
        hash.key?(:all) || hash.key?(:any)
      end
    end
  end
end
