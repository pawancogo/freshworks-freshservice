# frozen_string_literal: false

require 'spec_helper'

describe Workflow::NodeLimit do

  before(:each) do
    @account.reload
    @account.make_current
  end

  # node_count_for_specified_path(tree, type, node_count, root, leaf_node = nil)
  it 'Should return node count when adding node at end - timer' do
    test_object = Workflow::NodeLimit.new({type: :timer, flow: workflow_flow, prev_node: 80014})
    response = test_object.safe_send(:exceed_limit?)
    expect(response).to eq(true)
  end

  # node_count_for_specified_path(tree, type, node_count, root, leaf_node = nil)
  it 'Should return false when node added in between wih lesser limit  - timer' do
    test_object = Workflow::NodeLimit.new({type: :timer, flow: workflow_flow, prev_node: 20005, next_node: 80003})
    response = test_object.safe_send(:exceed_limit?)
    expect(response).to eq(false)
  end

  # node_count_for_specified_path(tree, type, node_count, root, leaf_node = nil)
  it 'Should return true when node added in between wih exceeding limit - timer' do
    test_object = Workflow::NodeLimit.new({type: :timer, flow: workflow_flow, prev_node: 20005, next_node: 80001})
    response = test_object.safe_send(:exceed_limit?)
    expect(response).to eq(true)
  end

  it 'transform_branch_name {0 => 20001}  to {L => 20001}' do
    object = Object.new.extend(Workflow::NodeLimitHelper)
    object.instance_variable_set(:@branch_path, {0 => :L})
    object.instance_variable_set(:@backtracing_tree, {})
    response = object.transform_branch_name({0 => 20001, L: 20002}, 1)
    expect(response).to eq({ L: 20002 })
  end

  private

  def workflow_flow
    {1 => {0 => 20001}, 20001 => {0 => 20004, 1 => 20005}, 20005 => {1 => 80001, 0 => 80003}, 80001 => 80002, 80002 => 2, 2 => {2 => 20006}, 20006 => {0 => 80005, 1 => 80006}, 80006 => 80007, 80007 => 3, 3 => {2 => 80008, 1 => 80009}, 20004 => { 0 => 80010, 1 => 80011}, 80009 => 80012, 80012 => 80013, 80013 => 80014}
  end

  def tree
    {1 => {L: 20001}, 20001 => {L: 20004, R: 20005}, 20005 => {R: 80001, L: 80003}, 80001 => {L: 80002}, 80002 => {L: 2}, 2 => {L: 20006}, 20006 => {L: 80005, R: 80006}, 80006 => {L: 80007}, 80007 => {L: 3}, 3 => {L: 80008, R: 80009}, 20004 => {L: 80010, R: 80011}, 80009 => {L: 80012}, 80012 => {L: 80013}, 80013 => {L: 80014}}
  end
end
