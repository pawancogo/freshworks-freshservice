# frozen_string_literal: true

require "#{ROOT}/components/task/lib/task/services/business_rule/pre_processor.rb"

RSpec.describe Task::Services::BusinessRule::PreProcessor, type: :unit do
  before(:all) do
    String.class_eval do
      def demodulize
        split('::').last
      end
    end
  end

  let(:entity) { double('Entity', taskable_type: 'Helpdesk::Ticket') }
  let(:current_user) { double('User') }
  let(:context) do
    {
      entity: entity,
      params: {},
      action: :create,
      is_mobile: false,
      module_type: :task,
      private_api: false
    }
  end
  let(:response_builder_class) { class_double('ItilBusinessRuleCore::ValidationResult') }
  let(:feature_validator_class) { class_double('ItilBusinessRuleCore::FeatureValidator') }
  let(:serializer_service_class) { class_double('Task::Services::BusinessRule::SerializerService') }
  let(:pre_processor) do
    described_class.new(
      context: context,
      response_builder_class: response_builder_class,
      feature_validator_class: feature_validator_class,
      serializer_service_class: serializer_service_class
    )
  end

  let(:feature_validator) { instance_double('ItilBusinessRuleCore::FeatureValidator') }
  let(:serializer_service) { instance_double('Task::Services::BusinessRule::SerializerService') }
  let(:validation_result) { instance_double('ItilBusinessRuleCore::ValidationResult') }

  before do
    stub_const('User', double('User', current: current_user))
    stub_const('ItilBusinessRuleCore::ValidationResult', response_builder_class.as_stubbed_const)
    stub_const('ItilBusinessRuleCore::FeatureValidator', feature_validator_class.as_stubbed_const)
    stub_const('Task::Services::BusinessRule::SerializerService', serializer_service_class.as_stubbed_const)
    allow(feature_validator_class).to receive(:new).and_return(feature_validator)
    allow(serializer_service_class).to receive(:new).and_return(serializer_service)
    allow(response_builder_class).to receive(:new).and_return(validation_result)
  end

  describe '#initialize' do
    it 'initializes with context' do
      expect(pre_processor.context).to eq(context)
    end

    it 'initializes with response_builder_class' do
      expect(pre_processor.response_builder_class).to eq(response_builder_class)
    end

    it 'initializes with feature_validator_class' do
      expect(pre_processor.feature_validator_class).to eq(feature_validator_class)
    end

    it 'initializes with serializer_service_class' do
      expect(pre_processor.serializer_service_class).to eq(serializer_service_class)
    end

    it 'uses default classes when not provided' do
      pre_processor = described_class.new(context: context)
      expect(pre_processor.response_builder_class).to eq(ItilBusinessRuleCore::ValidationResult)
      expect(pre_processor.feature_validator_class).to eq(ItilBusinessRuleCore::FeatureValidator)
      expect(pre_processor.serializer_service_class).to eq(Task::Services::BusinessRule::SerializerService)
    end
  end

  describe '#execute' do
    context 'when business rules are enabled' do
      before do
        allow(feature_validator).to receive(:validate).and_return(true)
        allow(serializer_service).to receive(:execute).and_return({ saved_entity: {}, modified_entity: {}, meta_info: {}, errors: [] })
        allow(response_builder_class).to receive(:new).and_return(validation_result)
      end

      it 'calls serializer_service and returns response' do
        result = pre_processor.execute

        expect(serializer_service).to have_received(:execute)
        expect(result).to eq(validation_result)
      end

      it 'handles response with errors' do
        allow(serializer_service).to receive(:execute).and_return({ errors: ['Error message'] })
        allow(response_builder_class).to receive(:new).and_return(validation_result)

        pre_processor.execute

        expect(response_builder_class).to have_received(:new).with(
          success: false,
          response: {},
          errors: ['Error message'],
          private_api: false
        )
      end
    end

    context 'when business rules are disabled' do
      before do
        allow(feature_validator).to receive(:validate).and_return(false)
        allow(response_builder_class).to receive(:new).and_return(validation_result)
      end

      it 'returns empty response without calling serializer_service' do
        result = pre_processor.execute

        expect(serializer_service_class).not_to have_received(:new)
        expect(result).to eq(validation_result)
      end
    end
  end

  describe '#handle_response' do
    it 'builds response with success when no errors' do
      response = { saved_entity: { id: 1, subject: 'Test' }, modified_entity: { id: 1, status: 2 }, meta_info: { workspace_id: 123 } }
      allow(response_builder_class).to receive(:new).and_return(validation_result)

      pre_processor.send(:handle_response, response)

      expect(response_builder_class).to have_received(:new).with(
        success: true,
        response: response,
        errors: nil,
        private_api: false
      )
    end

    it 'builds response with failure when errors present' do
      response = { saved_entity: { id: 1 }, errors: ['Validation failed'] }
      allow(response_builder_class).to receive(:new).and_return(validation_result)

      pre_processor.send(:handle_response, response)

      expect(response_builder_class).to have_received(:new).with(
        success: false,
        response: { saved_entity: { id: 1 } },
        errors: ['Validation failed'],
        private_api: false
      )
    end
  end

  describe '#empty_response' do
    it 'calls handle_response with empty hash' do
      allow(response_builder_class).to receive(:new).and_return(validation_result)

      pre_processor.send(:empty_response)

      expect(response_builder_class).to have_received(:new).with(
        success: true,
        response: {},
        errors: nil,
        private_api: false
      )
    end
  end

  describe '#entity' do
    it 'returns entity from context' do
      expect(pre_processor.send(:entity)).to eq(entity)
    end
  end

  describe '#request_params' do
    it 'returns params from context' do
      context_with_params = context.merge(params: { subject: 'Test', status: 1 })
      pre_processor = described_class.new(context: context_with_params)

      expect(pre_processor.send(:request_params)).to eq({ subject: 'Test', status: 1 })
    end
  end

  describe '#options' do
    it 'builds options hash from context' do
      options = pre_processor.send(:options)

      expect(options).to eq({
        action: :create,
        is_mobile: false,
        module_type: :task,
        private_api: false,
        parent_model: :ticket
      })
    end

    it 'converts is_mobile to boolean' do
      context_with_mobile = context.merge(is_mobile: 'true')
      pre_processor = described_class.new(context: context_with_mobile)

      expect(pre_processor.send(:options)[:is_mobile]).to be true
    end

    it 'treats nil is_mobile as false' do
      context_with_nil_mobile = context.merge(is_mobile: nil)
      pre_processor = described_class.new(context: context_with_nil_mobile)

      expect(pre_processor.send(:options)[:is_mobile]).to be false
    end
  end

  describe '#parent_model' do
    it 'extracts parent model from entity taskable_type' do
      result = pre_processor.send(:parent_model)
      expect(result).to eq(:ticket)
    end
  end

  describe '#private_api?' do
    it 'returns private_api from context' do
      expect(pre_processor.send(:private_api?)).to be false
    end

    it 'returns true when private_api is true in context' do
      context_with_private_api = context.merge(private_api: true)
      pre_processor = described_class.new(context: context_with_private_api)

      expect(pre_processor.send(:private_api?)).to be true
    end
  end

  describe '#current_user' do
    it 'returns User.current' do
      expect(pre_processor.send(:current_user)).to eq(current_user)
    end
  end

  describe '#business_rules_enabled?' do
    it 'calls feature_validator.validate' do
      allow(feature_validator).to receive(:validate).and_return(true)

      pre_processor.send(:business_rules_enabled?)

      expect(feature_validator).to have_received(:validate)
    end

    it 'returns true when feature_validator validates successfully' do
      allow(feature_validator).to receive(:validate).and_return(true)

      expect(pre_processor.send(:business_rules_enabled?)).to be true
    end

    it 'returns false when feature_validator validation fails' do
      allow(feature_validator).to receive(:validate).and_return(false)

      expect(pre_processor.send(:business_rules_enabled?)).to be false
    end
  end

  describe '#feature_validator' do
    it 'memoizes feature_validator instance' do
      validator1 = pre_processor.send(:feature_validator)
      validator2 = pre_processor.send(:feature_validator)

      expect(validator1).to eq(validator2)
      expect(feature_validator_class).to have_received(:new).once
    end
  end

  describe '#serializer_service' do
    it 'memoizes serializer_service instance' do
      service1 = pre_processor.send(:serializer_service)
      service2 = pre_processor.send(:serializer_service)

      expect(service1).to eq(service2)
      expect(serializer_service_class).to have_received(:new).once
    end
  end

  describe '#success?' do
    it 'returns true when errors is nil' do
      response = { saved_entity: {} }
      result = pre_processor.send(:success?, response)

      expect(result).to be true
    end

    it 'returns true when errors is empty array' do
      response = { saved_entity: {}, errors: [] }
      result = pre_processor.send(:success?, response)

      expect(result).to be true
    end

    it 'returns false when errors present' do
      response = { saved_entity: {}, errors: ['Error'] }
      result = pre_processor.send(:success?, response)

      expect(result).to be false
    end
  end
end
