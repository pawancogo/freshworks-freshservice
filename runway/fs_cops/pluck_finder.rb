# frozen_string_literal: true

class RuboCop::Cop::PluckFinder < RuboCop::Cop::Base
  extend RuboCop::Cop::AutoCorrector
  MSG = 'Please avoid using pluck(:id). Use ids instead'.freeze
  def on_send(node)
    if pluck_finder?(node)
      add_offense(node.loc.selector) do |corrector|
        internal_expression = node.children.first.source
        corrector.replace(node.loc.selector, "#{internal_expression}.ids")
      end
    end
  end

  private

  def pluck_finder?(node)
    _receiver_node, method_name, *arg_nodes = *node
    (:pluck == method_name) and (arg_nodes.length == 1) and not_splat_op_check?(arg_nodes) and arg_nodes.first.value.to_sym == :id
  end

  def not_splat_op_check?(node)
    node.first.type != :splat
  end

  def message(node)
    format(MSG)
  end
end
