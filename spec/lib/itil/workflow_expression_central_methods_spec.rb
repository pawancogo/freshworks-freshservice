# frozen_string_literal: true
require 'spec_helper'

describe Itil::WorkflowExpressionCentralMethods do
  setup :activate_authlogic
  include Itil::WorkflowExpressionCentralMethods

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'Expression' do
    it 'Build Expression params' do
      node_changes = [{ output_type: '1', exp_body: "addDays('1997-10-12', 2)", label_id: '1'}, {output_type: '4', exp_body: "addMonths('1997-10-23', 2)", label_id: '1'}]
      result = build_expression_changes(node_changes)
      changes = { exp_body: ["addDays('1997-10-12', 2)", "addMonths('1997-10-23', 2)"], output_type: %w(String Date) }
      expect(result).to eq(changes)
    end
  end
end
