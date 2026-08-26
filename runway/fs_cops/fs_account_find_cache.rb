# frozen_string_literal: true
module RuboCop
  module Cop
    module FsCops
      class FsAccountFindCache < RuboCop::Cop::Base
        CACHE_MSG = 'Use fetch_by_id to fetch the account information from cache'

        def on_send(node)
          return unless db_find?(node) || db_find_by_id?(node)
          add_offense(node, message: CACHE_MSG)
        end

        def db_find?(node)
          _receiver_node, method_name, *arg_nodes = *node
          (:find == method_name) and (arg_nodes.length == 1) and account_class?(_receiver_node)
        end

        def db_find_by_id?(node)
          _receiver_node, method_name, *arg_nodes = *node
          (:find_by == method_name) and (arg_nodes.first.keys.size == 1) and account_class?(_receiver_node) and (arg_nodes.first.keys.first.value == :id)
        end

        def_node_matcher :account_class?, <<~PATTERN
          (const nil? :Account)
        PATTERN
      end
    end
  end
end
