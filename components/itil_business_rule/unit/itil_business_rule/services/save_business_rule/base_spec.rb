# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/save_business_rule/base"

RSpec.describe ItilBusinessRule::Services::SaveBusinessRule::Base, type: :unit do
  let(:scoper_class)         { class_double('ItilBusinessRule::ListBusinessRulesService') }
  let(:params_sanitizer)     { class_double('ItilBusinessRule::ConfigParamsSanitizer') }
  let(:params_validator)     { class_double('ItilBusinessRule::ConfigParamsValidation') }
  let(:delegator_validator)  { class_double('ItilBusinessRule::ConfigDelegatorValidation') }

  def build_base(params = {}, current_module: :problem)
    described_class.new(
      current_module: current_module,
      scoper_class: scoper_class,
      params_sanitizer: params_sanitizer,
      params_validator: params_validator,
      delegator: delegator_validator
    ).tap { |b| b.instance_variable_set(:@params, params) }
  end

  describe '#sanitize_params' do
    it 'delegates to injected params_sanitizer and returns sanitized params' do
      params = { name: 'x' }
      base = build_base(params)
      sanitizer_instance = instance_double('ItilBusinessRule::ConfigParamsSanitizer')
      expect(params_sanitizer).to receive(:new).with(params: params).and_return(sanitizer_instance)
      expect(sanitizer_instance).to receive(:sanitize).and_return({ name: 'y' })
      expect(base.send(:sanitize_params)).to eq({ name: 'y' })
    end
  end

  describe '#validate_params' do
    it 'wraps injected params_validator with validation_success?' do
      base = build_base({ action: :save_business_rule, foo: 'bar' })
      validator_instance = instance_double('ItilBusinessRule::ConfigParamsValidation')
      expect(params_validator).to receive(:new).with({ action: :save_business_rule, foo: 'bar' }).and_return(validator_instance)
      expect(base).to receive(:validation_success?).with(validator_instance).and_return({ success: true })
      expect(base.send(:validate_params)).to eq({ success: true })
    end
  end

  describe '#delegator_validation' do
    it 'wraps injected delegator with validation_success?' do
      base = build_base({})
      item = double('item')
      delegator_instance = instance_double('ItilBusinessRule::ConfigDelegatorValidation')
      expect(delegator_validator).to receive(:new).with(item).and_return(delegator_instance)
      expect(base).to receive(:validation_success?).with(delegator_instance).and_return({ success: false, item: delegator_instance })
      expect(base.send(:delegator_validation, item)).to eq({ success: false, item: delegator_instance })
    end
  end

  describe '#validation_success?' do
    it 'returns success when validator.valid? is true' do
      base = build_base({})
      validator = instance_double('Validator', valid?: true)
      expect(base.send(:validation_success?, validator)).to eq({ success: true, item: nil })
    end

    it 'returns failure when validator.valid? is false' do
      base = build_base({})
      validator = instance_double('Validator', valid?: false)
      expect(base.send(:validation_success?, validator)).to eq({ success: false, item: validator })
    end
  end

  describe '#assign_params' do
    it 'assigns attributes into item and returns it' do
      params = { name: 'rule' }
      base = build_base(params)
      item = double('item')
      expect(item).to receive(:assign_attributes).with(params)
      expect(base.send(:assign_params, item)).to eq(item)
    end
  end

  describe '#save_item' do
    it 'returns success when item.save returns true' do
      base = build_base({})
      item = double('item', save: true)
      expect(base.send(:save_item, item)).to eq({ success: true, item: item })
    end

    it 'returns failure when item.save returns false' do
      base = build_base({})
      item = double('item', save: false)
      expect(base.send(:save_item, item)).to eq({ success: false, item: item })
    end
  end

  describe '#scoper' do
    it 'instantiates scoper_class and calls default_scoper once, memoizing the result' do
      base = build_base({}, current_module: :problem)
      scoper_instance = instance_double('ItilBusinessRule::ListBusinessRulesService')
      expect(scoper_class).to receive(:new).with(current_module: :problem, ws_context: true).once.and_return(scoper_instance)
      expect(scoper_instance).to receive(:default_scoper).once.and_return(:scoper_obj)
      first = base.send(:scoper)
      second = base.send(:scoper)
      expect(first).to eq(:scoper_obj)
      expect(second).to eq(:scoper_obj)
    end
  end
end
