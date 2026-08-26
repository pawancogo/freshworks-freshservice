# frozen_string_literal: true

# Minimal present?/blank? to avoid ActiveSupport dependency in unit tests
unless Object.method_defined?(:present?)
  class Object
    def blank?
      respond_to?(:empty?) ? !!empty? : !self
    end
    def present?
      present?
    end
  end
end

require "#{ROOT}/components/itil_business_rule/app/services/itil_business_rule/executor_configs_service"

RSpec.describe ItilBusinessRule::ExecutorConfigsService, type: :unit do
  let(:params) do
    {
      user_type: 'agent',
      form_type: 'edit',
      module_type: 'problem',
      module_id: 123,
      action: 'list_executor_configs'
    }
  end

  let(:params_validator) { class_double('ItilBusinessRule::ConfigParamsValidation') }
  let(:form_factory_class) { class_double('ItilBusinessRule::Services::ExecutorConfigs::FormFactory') }
  let(:delegator) { class_double('ItilBusinessRule::EntityValidator') }
  let(:form_instance) { instance_double('ItilBusinessRule::Services::ExecutorConfigs::Forms::Base') }
  let(:validator_instance) { instance_double('ItilBusinessRule::ConfigParamsValidation') }
  let(:delegator_instance) { instance_double('ItilBusinessRule::EntityValidator') }

  let(:executor_configs_data) do
    [
      { id: 1, name: 'Rule 1', conditions: [], actions: [] },
      { id: 2, name: 'Rule 2', conditions: [], actions: [] }
    ]
  end

  before do
    stub_const('ItilBusinessRule::ConfigParamsValidation', class_double('ItilBusinessRule::ConfigParamsValidation').as_stubbed_const)
    stub_const('ItilBusinessRule::Services::ExecutorConfigs::FormFactory', class_double('ItilBusinessRule::Services::ExecutorConfigs::FormFactory').as_stubbed_const)
    stub_const('ItilBusinessRule::EntityValidator', class_double('ItilBusinessRule::EntityValidator').as_stubbed_const)

    allow(params_validator).to receive(:new).and_return(validator_instance)
    allow(form_factory_class).to receive(:build).and_return(form_instance)
    allow(delegator).to receive(:new).and_return(delegator_instance)
    allow(form_instance).to receive(:executor_configs_as_json).and_return(executor_configs_data)

    # Default stubs to prevent unexpected message errors
    allow(validator_instance).to receive(:valid?).and_return(true)
    allow(delegator_instance).to receive(:valid?).and_return(true)

    allow_any_instance_of(Hash).to receive(:deep_symbolize_keys) do |hash|
      hash.each_with_object({}) do |(k, v), result|
        result[k.to_sym] = v.is_a?(Hash) ? v.deep_symbolize_keys : v
      end
    end
  end

  subject(:service) do
    described_class.new(
      params: params,
      action: params[:action],
      params_validator: params_validator,
      form_factory_class: form_factory_class,
      delegator: delegator
    )
  end

  describe '#call' do
    context 'when params validation fails' do
      before do
        allow(validator_instance).to receive(:valid?).and_return(false)
        allow(validator_instance).to receive(:errors).and_return(['Invalid params'])
      end

      it 'returns validation failure' do
        result = service.call
        expect(result[:success]).to be false
        expect(result[:item]).to eq(validator_instance)
      end

      it 'does not proceed to delegator validation' do
        expect(delegator).not_to receive(:new)
        service.call
      end

      it 'does not call form factory' do
        expect(form_factory_class).not_to receive(:build)
        service.call
      end
    end

    context 'when params validation passes' do
      before do
        allow(validator_instance).to receive(:valid?).and_return(true)
      end

      context 'when module_id is present and delegator validation fails' do
        before do
          allow(delegator_instance).to receive(:valid?).and_return(false)
          allow(delegator_instance).to receive(:errors).and_return(['Entity validation failed'])
        end

        it 'returns delegator failure' do
          result = service.call
          expect(result[:success]).to be false
          expect(result[:item]).to eq(delegator_instance)
        end

        it 'sanitizes fields before delegator validation' do
          expect(service).to receive(:sanitize_fields)
          service.call
        end

        it 'does not call form factory when delegator fails' do
          expect(form_factory_class).not_to receive(:build)
          service.call
        end
      end

      context 'when module_id is blank' do
        let(:params_without_module_id) do
          params.merge(module_id: nil)
        end

        subject(:service_without_module_id) do
          described_class.new(
            params: params_without_module_id,
            action: params_without_module_id[:action],
            params_validator: params_validator,
            form_factory_class: form_factory_class,
            delegator: delegator
          )
        end

        it 'skips delegator validation' do
          expect(delegator).not_to receive(:new)
          result = service_without_module_id.call
          expect(result[:success]).to be true
        end

        it 'proceeds directly to list_executor_configs' do
          result = service_without_module_id.call
          expect(result[:success]).to be true
          expect(result[:item][:business_rules]).to be_an(Array)
        end
      end

      context 'when all validations pass' do
        before do
          allow(delegator_instance).to receive(:valid?).and_return(true)
        end

        it 'returns success with business rules data' do
          result = service.call
          expect(result[:success]).to be true
          expect(result[:item]).to have_key(:business_rules)
          expect(result[:item][:business_rules]).to be_an(Array)
        end

        it 'symbolizes keys in business rules data' do
          result = service.call
          business_rules = result[:item][:business_rules]
          expect(business_rules.first).to have_key(:id)
          expect(business_rules.first).to have_key(:name)
        end

        it 'calls form factory with sanitized params' do
          expected_params = params.merge(
            user_type: :agent,
            form_type: :edit,
            module_type: :problem,
            module_id: 123
          )
          expect(form_factory_class).to receive(:build).with(expected_params)
          service.call
        end

        it 'gets executor configs from form' do
          expect(form_instance).to receive(:executor_configs_as_json).and_return(executor_configs_data)
          service.call
        end
      end
    end
  end

  describe '#sanitize_fields' do
    it 'converts user_type to symbol' do
      service.send(:sanitize_fields)
      expect(service.instance_variable_get(:@params)[:user_type]).to eq(:agent)
    end

    it 'converts form_type to symbol' do
      service.send(:sanitize_fields)
      expect(service.instance_variable_get(:@params)[:form_type]).to eq(:edit)
    end

    it 'converts module_type to symbol' do
      service.send(:sanitize_fields)
      expect(service.instance_variable_get(:@params)[:module_type]).to eq(:problem)
    end

    it 'converts module_id to integer when present' do
      service.send(:sanitize_fields)
      expect(service.instance_variable_get(:@params)[:module_id]).to eq(123)
    end

    it 'does not convert module_id when blank' do
      params[:module_id] = nil
      service.send(:sanitize_fields)
      expect(service.instance_variable_get(:@params)[:module_id]).to be_nil
    end

    it 'handles string module_id conversion' do
      params[:module_id] = '456'
      service.send(:sanitize_fields)
      expect(service.instance_variable_get(:@params)[:module_id]).to eq(456)
    end
  end

  describe '#list_executor_configs' do
    it 'formats business rules with symbolized keys' do
      result = service.send(:list_executor_configs)
      expect(result[:business_rules]).to be_an(Array)
      expect(result[:business_rules].first).to have_key(:id)
      expect(result[:business_rules].first).to have_key(:name)
    end

    it 'deep symbolizes all keys in executor configs' do
      executor_configs_with_nested = [
        { id: 1, metadata: { created_at: '2023-01-01' } }
      ]
      allow(form_instance).to receive(:executor_configs_as_json).and_return(executor_configs_with_nested)

      result = service.send(:list_executor_configs)
      expect(result[:business_rules].first[:metadata]).to have_key(:created_at)
    end
  end

  describe '#validate_params' do
    it 'creates validator with params and action' do
      expect(params_validator).to receive(:new).with(params.merge(action: params[:action]))
      service.send(:validate_params)
    end

    it 'returns success when validator is valid' do
      allow(validator_instance).to receive(:valid?).and_return(true)
      result = service.send(:validate_params)
      expect(result[:success]).to be true
    end

    it 'returns failure when validator is invalid' do
      allow(validator_instance).to receive(:valid?).and_return(false)
      result = service.send(:validate_params)
      expect(result[:success]).to be false
      expect(result[:item]).to eq(validator_instance)
    end
  end

  describe '#delegator_validation' do
    it 'creates delegator with params' do
      expect(delegator).to receive(:new).with(params)
      service.send(:delegator_validation)
    end

    it 'returns success when delegator is valid' do
      allow(delegator_instance).to receive(:valid?).and_return(true)
      result = service.send(:delegator_validation)
      expect(result[:success]).to be true
    end

    it 'returns failure when delegator is invalid' do
      allow(delegator_instance).to receive(:valid?).and_return(false)
      result = service.send(:delegator_validation)
      expect(result[:success]).to be false
      expect(result[:item]).to eq(delegator_instance)
    end
  end

  describe '#validation_success?' do
    let(:mock_validator) { double('Validator') }

    it 'returns success when validator is valid' do
      allow(mock_validator).to receive(:valid?).and_return(true)
      result = service.send(:validation_success?, mock_validator)
      expect(result[:success]).to be true
    end

    it 'returns failure when validator is invalid' do
      allow(mock_validator).to receive(:valid?).and_return(false)
      result = service.send(:validation_success?, mock_validator)
      expect(result[:success]).to be false
      expect(result[:item]).to eq(mock_validator)
    end
  end

  describe '#failure' do
    let(:error_item) { 'error_message' }

    it 'returns failure hash with item' do
      result = service.send(:failure, error_item)
      expect(result[:success]).to be false
      expect(result[:item]).to eq(error_item)
    end
  end

  describe '#success' do
    it 'returns success hash with nil item when no item provided' do
      result = service.send(:success)
      expect(result[:success]).to be true
      expect(result[:item]).to be_nil
    end

    it 'returns success hash with provided item' do
      item = { data: 'test' }
      result = service.send(:success, item)
      expect(result[:success]).to be true
      expect(result[:item]).to eq(item)
    end
  end

  describe 'initialization' do
    it 'sets instance variables correctly' do
      expect(service.instance_variable_get(:@params)).to eq(params)
      expect(service.instance_variable_get(:@params_validator)).to eq(params_validator)
      expect(service.instance_variable_get(:@form_factory_class)).to eq(form_factory_class)
      expect(service.instance_variable_get(:@delegator)).to eq(delegator)
      expect(service.instance_variable_get(:@action)).to eq(params[:action])
    end

    it 'uses default classes when not provided' do
      default_service = described_class.new(params: params, action: 'test')
      expect(default_service.instance_variable_get(:@params_validator)).to eq(ItilBusinessRule::ConfigParamsValidation)
      expect(default_service.instance_variable_get(:@form_factory_class)).to eq(ItilBusinessRule::Services::ExecutorConfigs::FormFactory)
      expect(default_service.instance_variable_get(:@delegator)).to eq(ItilBusinessRule::EntityValidator)
    end
  end
end
