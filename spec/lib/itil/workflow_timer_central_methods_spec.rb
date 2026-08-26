# frozen_string_literal: true
require 'spec_helper'

describe Itil::WorkflowTimerCentralMethods do
  setup :activate_authlogic
  include Itil::WorkflowTimerCentralMethods

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'Timer central methods' do
    it 'bulid timer format update' do
      node_changes = [{time: {value: 5, format: '1'}, based_on: {value: "2", type: "2", type_id: "1" }}, {time: {value: 10, format: '2'}, based_on: {value: "2", type: "2", type_id: "1" }}]
      result = build_timer_changes(node_changes)
      change = {time_value: [5, 10], time_format: %w(1 2), based_on_value: %w(2 2), based_on_type: %w(2 2), based_on_id: %w(1 1)}
      expect(result).to eq(change)
    end
  end
end
