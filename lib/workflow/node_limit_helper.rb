# frozen_string_literal: true
module Workflow::NodeLimitHelper
  # flow  = {1=>20001, 20001=>{0=>20004, 1=>20005}, 20005=>{1=>40001, 0=>40003}, 40001=>40002, 40002=>2, 2=>{2=>20006}, 20006=>{0=>40005, 1=>40006}, 40006=>40007, 40007=>3, 3=>{2=>40008, 1=>40009}}
  # Output = {1=>{:L=>20001}, 20001=>{:L=>20004, :R=>20005}, 20005=>{:R=>40001, :L=>40003}, 40001=>{:L=>40002}, 40002=>{:L=>2}, 2=>{:L=>20006}, 20006=>{:L=>40005, :R=>40006}, 40006=>{:L=>40007}, 40007=>{:L=>3}, 3=>{:L=>40008, :R=>40009}}
  def construct_tree
    @backtracing_tree = {}
    @tree.each do |k, v|
      if v.is_a?(Hash)
        @tree[k] = transform_branch_name(v, k)
      else
        @tree[k] = { L: v }
        @backtracing_tree[v] = k
      end
    end
  end

  # change {2=>40008, 1=>40009} to {:L=>40008, :R=>40009}
  def transform_branch_name(value, parent_k)
    new_key_value = {}
    value.each do |k, v|
      new_key = k.in?(@branch_path.values) ? k : @branch_path[k]
      new_key_value[new_key] = v
      @backtracing_tree[v] = parent_k
    end
    new_key_value
  end

  def node_type(curr_node)
    Workflow::WORKFLOW_CONSTANTS.each do |key, val_range|
      return key if val_range.cover? curr_node.to_i
    end
    :subflow_def if Workflow::SubflowDef::TYPES[:subflow] == curr_node.to_i
  end

  # returns node count of type 'type' between root and given end_node
  # returns max note count of type 'type' for given root node till end when end_node is not given
  def node_count_for_specified_path(root, end_node = nil)
    return self_count(root) if (end_node.present? && root == end_node) || @tree[root].blank?
    # left tree
    left_count = node_count_for_specified_path(@tree[root][:L], end_node)
    # right tree
    right_count = node_count_for_specified_path(@tree[root][:R], end_node)
    return self_count(root) + max_count(left_count, right_count)
  end

  # returns node count of type 'type' between main event  and given node
  # this method use back tracking from node to event as it would be a single path to reach main event node
  def backtravesal_count(node)
    return self_count(node) if @backtracing_tree[node].blank?
    return self_count(node) + backtravesal_count(@backtracing_tree[node])
  end

  def max_count(left_count, right_count)
    (left_count >= right_count) ? left_count : right_count
  end

  def self_count(root)
    (node_type(root) == @type) ? 1 : 0
  end
end
