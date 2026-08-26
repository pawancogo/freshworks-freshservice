# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/save_business_rule/update"

RSpec.describe ItilBusinessRule::Services::SaveBusinessRule::Update, type: :unit do
  let(:params) do
    {
      name: 'Rule',
      module_type: :problem,
      description: 'D',
      condition_data: { all: [] },
      action_data: { action: [] }
    }
  end
  let(:config_id) { 10 }
  let(:scoper) { double('Scoper') }
  let(:item) { instance_double('BusinessRule', save: true) }

  before do
    # Stub collaborator classes referenced in Base initializer
    stub_const('ItilBusinessRule::ListBusinessRulesService', Class.new) unless defined?(ItilBusinessRule::ListBusinessRulesService)
    stub_const('ItilBusinessRule::ConfigParamsSanitizer', Class.new) unless defined?(ItilBusinessRule::ConfigParamsSanitizer)
    stub_const('ItilBusinessRule::ConfigParamsValidation', Class.new) unless defined?(ItilBusinessRule::ConfigParamsValidation)
    stub_const('ItilBusinessRule::ConfigDelegatorValidation', Class.new) unless defined?(ItilBusinessRule::ConfigDelegatorValidation)

    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:scoper).and_return(scoper)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:sanitize_params).and_return(params)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:assign_params) { |_, obj| obj }
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:delegator_validation).and_return({ success: true })
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:validate_params).and_return({ success: true })
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:save_item) { |_, obj| { success: true, item: obj } }
  end

  it 'returns validation failure when params are invalid' do
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:validate_params).and_return({ success: false, item: :invalid })
    result = described_class.new(params: params, config_id: config_id).call
    expect(result).to eq({ success: false, item: :invalid })
  end

  it 'returns delegator failure when delegator_validation fails' do
    allow(scoper).to receive(:find_by).with(id: config_id).and_return(item)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:delegator_validation).and_return({ success: false, item: :delegator_invalid })
    result = described_class.new(params: params, config_id: config_id).call
    expect(result).to eq({ success: false, item: :delegator_invalid })
  end

  it 'returns success when save_item succeeds' do
    allow(scoper).to receive(:find_by).with(id: config_id).and_return(item)
    result = described_class.new(params: params, config_id: config_id).call
    expect(result).to eq({ success: true, item: item })
  end

  it 'assigns sanitized params and loads object via scoper.find_by' do
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:sanitize_params).and_return(params.merge(name: 'X'))
    expect(scoper).to receive(:find_by).with(id: config_id).and_return(item)
    expect_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:assign_params) { |inst, obj|
      expect(inst.instance_variable_get(:@params)[:name]).to eq('X')
      obj
    }
    described_class.new(params: params, config_id: config_id).call
  end

  it 'handles item not found by returning delegator result (success path still invokes delegator on nil)' do
    allow(scoper).to receive(:find_by).with(id: config_id).and_return(nil)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:delegator_validation).with(nil).and_return({ success: false, item: :not_found })
    result = described_class.new(params: params, config_id: config_id).call
    expect(result).to eq({ success: false, item: :not_found })
  end

  it 'when item not found but delegator passes, attempts save_item on nil and returns its result' do
    allow(scoper).to receive(:find_by).with(id: config_id).and_return(nil)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:delegator_validation).with(nil).and_return({ success: true })
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:save_item).with(nil).and_return({ success: false, item: nil })
    result = described_class.new(params: params, config_id: config_id).call
    expect(result).to eq({ success: false, item: nil })
  end

  it 'propagates save_item failure when save returns false' do
    allow(scoper).to receive(:find_by).with(id: config_id).and_return(item)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:save_item).and_return({ success: false, item: item })
    result = described_class.new(params: params, config_id: config_id).call
    expect(result).to eq({ success: false, item: item })
  end
end
