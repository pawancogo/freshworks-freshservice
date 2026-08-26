# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/app/services/itil_business_rule/reorder_business_rules_service"

RSpec.describe ItilBusinessRule::ReorderBusinessRulesService, type: :unit do
  let(:list_scoper) { class_double('ItilBusinessRule::ListBusinessRulesService') }
  let(:current_module) { :problem }

  it 'updates position and calls sneaky_save when position changes' do
    item1 = double('BR', id: 1, position: 1)
    item2 = double('BR', id: 2, position: 2)
    list_instance = instance_double('ItilBusinessRule::ListBusinessRulesService')
    expect(list_scoper).to receive(:new).with(current_module: :problem, ws_context: true).and_return(list_instance)
    expect(list_instance).to receive(:default_scoper).and_return([item1, item2])

    expect(item1).to receive(:position).and_return(1)
    expect(item1).to receive(:position=).with(2)
    expect(item1).to receive(:update_columns).with(position: 2)

    expect(item2).to receive(:position).and_return(2)
    expect(item2).not_to receive(:position=)
    expect(item2).not_to receive(:update_columns)

    service = described_class.new(current_module: current_module, new_positions: { '1' => 2, '2' => 2 }, list_scoper: list_scoper)
    service.call
  end

  it 'does nothing when positions are unchanged for all items' do
    item = double('BR', id: 10, position: 5)
    list_instance = instance_double('ItilBusinessRule::ListBusinessRulesService')
    expect(list_scoper).to receive(:new).with(current_module: :problem, ws_context: true).and_return(list_instance)
    expect(list_instance).to receive(:default_scoper).and_return([item])

    expect(item).to receive(:position).and_return(5)
    expect(item).not_to receive(:position=)
    expect(item).not_to receive(:sneaky_save)

    described_class.new(current_module: current_module, new_positions: { '10' => 5 }, list_scoper: list_scoper).call
  end
end
