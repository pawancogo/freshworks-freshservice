# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/save_business_rule/toggle_state"

RSpec.describe ItilBusinessRule::Services::SaveBusinessRule::ToggleState, type: :unit do
  let(:params_active_true) { { module_type: :problem, state: true } }
  let(:params_active_false) { { module_type: :problem, state: false } }
  let(:config_id) { 55 }
  let(:scoper) { double('Scoper') }
  let(:item) { double('BusinessRule', state: nil) }

  before do
    # Constants
    stub_const('ItilBusinessRule::Constants::STATE', { inactive: 0, active: 1 })
    # Collabs from Base
    stub_const('ItilBusinessRule::ListBusinessRulesService', Class.new) unless defined?(ItilBusinessRule::ListBusinessRulesService)
    stub_const('ItilBusinessRule::ConfigParamsSanitizer', Class.new) unless defined?(ItilBusinessRule::ConfigParamsSanitizer)
    stub_const('ItilBusinessRule::ConfigParamsValidation', Class.new) unless defined?(ItilBusinessRule::ConfigParamsValidation)
    stub_const('ItilBusinessRule::ConfigDelegatorValidation', Class.new) unless defined?(ItilBusinessRule::ConfigDelegatorValidation)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:scoper).and_return(scoper)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:save_item) { |_, obj| { success: true, item: obj } }
    allow(scoper).to receive(:find_by).with(id: config_id).and_return(item)
    allow(item).to receive(:state=)
  end

  it 'maps state true to active enum and assigns to item' do
    expect(item).to receive(:state=).with(1)
    result = described_class.new(params: params_active_true, config_id: config_id).call
    expect(result).to eq({ success: true, item: item })
  end

  it 'maps state false to inactive enum and assigns to item' do
    expect(item).to receive(:state=).with(0)
    result = described_class.new(params: params_active_false, config_id: config_id).call
    expect(result).to eq({ success: true, item: item })
  end

  it 'propagates save_item failure' do
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:save_item).and_return({ success: false, item: item })
    expect(item).to receive(:state=).with(1)
    result = described_class.new(params: params_active_true, config_id: config_id).call
    expect(result).to eq({ success: false, item: item })
  end

  it 'loads object via scoper.find_by' do
    expect(scoper).to receive(:find_by).with(id: config_id).and_return(item)
    described_class.new(params: params_active_true, config_id: config_id).call
  end
end
