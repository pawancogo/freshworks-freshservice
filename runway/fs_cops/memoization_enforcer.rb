# frozen_string_literal: true

require 'rubocop'

module RuboCop
  module Cop
    class MemoizationEnforcer < RuboCop::Cop::Base
      # This Cop identifies the usage of MemcacheKeys.fetch without memoization.
      # Memoization is a technique used to store the result of a method call in an instance variable.
      # This is done to avoid repeated computation of the same result and repeated IO calls in same process.

      # Use Cases:
      # Good: Memoized cache fetch inside begin block with a method call
      #  def onhold_and_closed_statuses_from_cache
      #   @onhold_and_closed_statuses_from_cache ||= begin
      #    key = MemcacheKeys.key(:temp, id)
      #   MemcacheKeys.fetch(key) { some_expression }
      #  end
      # end

      # Bad: Non-memoized cache fetch
      # def some_method
      #   MemcacheKeys.fetch("key") { some_expression }
      # end

      # Good: Memoized cache with an instance variable
      # def some_method
      #   @cache ||= MemcacheKeys.fetch(MemcacheKeys.key(:ticket_onhold_closed_statuses, self.id)) { Helpdesk::TicketStatus.onhold_and_closed_statuses(self) }
      # end

      # Bad: Non-memoized cache fetch
      # def some_method
      #   MemcacheKeys.fetch("key") { some_expression }
      # end

      # Good: Memoized with RequestStore
      #   def custom_translations_from_cache_temp_request_store(lang)
      #     RequestStore.store[:custom_translations] ||= begin
      #       key = MemcacheKeys.multi_key(:custom_translations, self.id, lang)
      #       MemcacheKeys.fetch(key) { CustomTranslate.cache_hash(lang) }
      #     end
      #   end

      MSG = 'Memoize the result of MemcacheKeys.fetch using instance variables to avoid repeated computation and IO calls.'.freeze

      def_node_matcher :memcache_fetch?, <<~PATTERN
        (send (const nil? :MemcacheKeys) :fetch ...)
      PATTERN

      def on_send(node)
        return unless memcache_fetch?(node)
        return if memoized?(node)
        add_offense(node, message: MSG)
      end

      private

      def memoized?(node)
        node.each_ancestor(:or_asgn, :def, :kwbegin, :block).any? do |ancestor|
          case (ancestor.type)
          when :or_asgn
            memoized_in_or_asgn?(ancestor, node)
          when :kwbegin
            memoized_in_kwbegin?(ancestor)
          when :block
            memoized_in_block?(ancestor)
          when :def
            memoized_in_def?(ancestor)
          end
        end
      end

      # If node is on the right side of an or_asgn, it is memoized.
      # Example: @a ||= MemcacheKeys.fetch(...)
      # Example: @cache[id] ||= MemcacheKeys.fetch(...)
      def memoized_in_or_asgn?(ancestor, node)
        lhs, rhs = *ancestor
        instance_variable_assignment?(lhs) && (rhs == node || (rhs.block_type? && rhs.children.first == node))
      end

      # If node is inside a kwbegin block, it is memoized.
      # Example: @a ||= begin; MemcacheKeys.fetch(...); end
      # Example: @cache[id] ||= begin; MemcacheKeys.fetch(...); end
      def memoized_in_kwbegin?(ancestor)
        ancestor.each_ancestor(:or_asgn).any? do |kwbegin_ancestor|
          lhs, rhs = *kwbegin_ancestor
          instance_variable_assignment?(lhs) && rhs == ancestor
        end
      end

      # If node is inside a block, it is memoized.
      # Example: @a ||= memoize_results { MemcacheKeys.fetch }
      # Instance variable defined in the block body is also considered memoized.
      def memoized_in_block?(ancestor)
        ancestor.method_name == :memoize_results || memoized_in_def?(ancestor)
      end

      # If node is inside a def, it is memoized.
      # Example: def some_method; return if instance_variable_defined?("@account_test_archival_entity_id"); account_test_archival_entity_id = MemcacheKeys.fetch{} end
      def memoized_in_def?(ancestor)
        ancestor.body&.descendants&.any? do |child|
          memoized_with_instance_variable?(child) ||
            memoized_with_request_store?(child)
        end
      end

      def memoized_with_instance_variable?(child)
        child.send_type? && child.method_name == :instance_variable_defined?
      end

      def memoized_with_request_store?(child)
        (child.send_type? && child.method_name == :store && child.receiver&.const_name == 'RequestStore') ||
          (child.const_type? && child.const_name == 'RequestStore' && child.parent&.send_type? && child.parent.method_name == :write)
      end

      # Check if the node represents an instance variable assignment
      # This includes both direct assignments (@cache) and indexed assignments (@cache[id])
      def instance_variable_assignment?(node)
        return false unless node

        # Direct instance variable assignment: @cache
        return true if node.ivasgn_type?

        # Indexed instance variable assignment: @cache[id]
        node.send_type? && node.receiver&.ivar_type? && node.method_name == :[]
      end
    end
  end
end
