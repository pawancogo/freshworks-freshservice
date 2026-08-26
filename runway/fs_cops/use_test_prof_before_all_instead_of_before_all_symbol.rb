# frozen_string_literal: true

module RuboCop
  module Cop
    # This cop enforces the use of `before_all` instead of `before(:all)` in RSpec specs.
    # The shorthand `before_all` is more readable and follows RSpec best practices.
    #
    # Examples:
    #
    #   # bad
    #   before(:all) do
    #     @user = create(:user)
    #   end
    #
    #   # good
    #   before_all do
    #     @user = create(:user)
    #   end
    #
    #   # bad
    #   before :all do
    #     @user = create(:user)
    #   end
    #
    #   # good
    #   before_all do
    #     @user = create(:user)
    #   end
    #
    class UseTestProfBeforeAllInsteadOfBeforeAllSymbol < Base
      extend AutoCorrector
      
      MSG = 'Use `before_all` instead of `before(:all)` or `before :all`'
      RESTRICT_ON_SEND = %i[before].freeze

      def_node_matcher :before_all_with_symbol?, <<~PATTERN
        (send nil? :before (sym :all) ...)
      PATTERN

      def on_send(node)
        return unless before_all_with_symbol?(node)
        
        add_offense(node, message: MSG) do |corrector|
          corrector.replace(node.source_range, corrected_source(node))
        end
      end

      private

      def corrected_source(node)
        if node.arguments.first&.type == :sym && node.arguments.first&.value == :all
          source = node.source
          # Handle both `before(:all)` and `before :all` patterns
          if source.include?('(')
            # Replace 'before(:all)' with 'before_all'
            source.sub(/before\s*\(\s*:all\s*\)/, 'before_all')
          else
            # Replace 'before :all' with 'before_all'
            source.sub(/before\s+:all/, 'before_all')
          end
        else
        end
      end
    end
  end
end
