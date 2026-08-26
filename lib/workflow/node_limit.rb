# frozen_string_literal: true
class Workflow::NodeLimit
  include Workflow::NodeLimitHelper

  def initialize(args)
    @type = args[:type].to_sym
    @tree = args[:flow]
    @next_node = args[:next_node]
    @prev_node = args[:prev_node]
    @limit = Workflow::Constants::NODE_COUNT_LIMIT_PER_BRANCH[@type]
    @branch_path = branch_path
  end

  def branch_path
    {
      0 => :L,
      1 => :R,
      2 => :L
    }
  end

  def exceed_limit?
    node_count_in_branch > @limit
  end

  def node_count_in_branch
    construct_tree
    prev_count = backtravesal_count(@prev_node)
    return prev_count unless @next_node
    prev_count + node_count_for_specified_path(@next_node)
  end
end
