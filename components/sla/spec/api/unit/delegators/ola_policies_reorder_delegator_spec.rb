# frozen_string_literal: true

RSpec.describe OlaPoliciesReorderDelegator do

  it 'invalid initial_items_position params passed should not work' do
    delegator_params = { reorderlist: { '34000014008' => 1, '34000013997' => 2 }, initial_items_position: {} }
    ola_policies_reorder_delegator = OlaPoliciesReorderDelegator.new(delegator_params)
    expect(ola_policies_reorder_delegator.valid?).to be_falsey
  end

  it 'invalid reorderlist params passed should not work' do
    delegator_params = { reorderlist: {}, initial_items_position: { '34000002842' => 2, '34000001929' => 1 } }
    ola_policies_reorder_delegator = OlaPoliciesReorderDelegator.new(delegator_params)
    expect(ola_policies_reorder_delegator.valid?).to be_falsey
  end

  it 'valid reorderlist params passed should work' do
    delegator_params = { reorderlist: { '34000002842' => 1, '34000001929' => 2 }, initial_items_position: { '34000002842' => 2, '34000001929' => 1 } }
    ola_policies_reorder_delegator = OlaPoliciesReorderDelegator.new(delegator_params)
    expect(ola_policies_reorder_delegator.valid?).to be_truthy
  end
end
