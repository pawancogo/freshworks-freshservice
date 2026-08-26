# frozen_string_literal: true
module RuboCop
  module Cop
    module FsCops
      class RestrictLhmMigration < RuboCop::Cop::Base
        LHM_REQUIRE_MSG = "Kindly don't push migration with require 'lhm' or containing 'Lhm'".freeze
        LHM_STRING = 'Lhm'.freeze

        def on_send(node)
          return unless lhm_require?(node)

          add_offense(node, message: LHM_REQUIRE_MSG)
        end

        def on_class(node)
          node.descendants.each do |descendant|
            add_offense(descendant, message: LHM_REQUIRE_MSG) if lhm_string?(descendant)
          end
        end

        def_node_matcher :lhm_require?, <<~PATTERN
          (send nil? :require (str "lhm"))
        PATTERN

        def_node_matcher :lhm_string?, <<~PATTERN
          (const nil? :Lhm)
        PATTERN

        private

        def contains_lhm?(str)
          str.include?(LHM_STRING)
        end
      end
    end
  end
end
