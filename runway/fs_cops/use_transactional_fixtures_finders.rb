# frozen_string_literal: true

class RuboCop::Cop::UseTransactionalFixturesFinders < RuboCop::Cop::Base
  ATTR_PROTECTED = 'Use global configuration for use_transactional_fixtures.'.freeze

  def_node_search :use_transactional_fixtures?, <<-PATTERN
     (send (...) :use_transactional_tests= (...))
    PATTERN

  def on_send(node)
    add_offense(node.loc.selector, message: format(ATTR_PROTECTED)) if use_transactional_fixtures?(node)
  end
  
end
