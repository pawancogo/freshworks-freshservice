# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/app/services/itil_business_rule/list_business_rules_service"

RSpec.describe ItilBusinessRule::ListBusinessRulesService, type: :unit do
  let(:workspace) { double('Workspace') }
  let(:relation) { double('Relation') }

  describe '#default_scoper and #scoper_by_position' do
    it 'uses business_rules when ws_context is false (default_scoper)' do
      svc = described_class.new(current_module: :problem, ws_context: false, workspace: workspace)
      expect(workspace).to receive(:business_rules).and_return(relation)
      expect(relation).to receive(:by_module).with(:problem).and_return(relation)
      expect(relation).not_to receive(:order_by_position)
      expect(svc.default_scoper).to eq(relation)
    end

    it 'uses ws_business_rules when ws_context is true (default_scoper)' do
      svc = described_class.new(current_module: 'problem', ws_context: true, workspace: workspace)
      expect(workspace).to receive(:ws_business_rules).and_return(relation)
      expect(relation).to receive(:by_module).with(:problem).and_return(relation)
      expect(relation).not_to receive(:order_by_position)
      expect(svc.default_scoper).to eq(relation)
    end

    it 'orders by position when using scoper_by_position' do
      svc = described_class.new(current_module: :problem, workspace: workspace)
      expect(workspace).to receive(:business_rules).and_return(relation)
      expect(relation).to receive(:by_module).with(:problem).and_return(relation)
      expect(relation).to receive(:order_by_position).and_return(:scoped)
      expect(svc.scoper_by_position).to eq(:scoped)
    end
  end
end
