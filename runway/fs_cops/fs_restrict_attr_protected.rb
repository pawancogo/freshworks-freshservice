# frozen_string_literal: true

class RuboCop::Cop::FsRestrictAttrProtected < RuboCop::Cop::Base
  MSG = 'Avoid using attr_protected/attr_accessible for mass assignment protection. Use strong parameters in controllers instead.'.freeze

  def_node_matcher :mass_assignment_protection?, <<-PATTERN
    (send nil? {:attr_protected :attr_accessible} ...)
  PATTERN

  def on_send(node)
    return unless mass_assignment_protection?(node)
    add_offense(node.loc.selector, message: MSG)
  end
end
