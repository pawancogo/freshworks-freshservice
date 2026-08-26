# frozen_string_literal: true

require "#{ROOT}/components/instance_management/lib/instance_management/modules/utils/formserv_field_processor"

RSpec.describe InstanceManagement::Modules::Utils::FormservFieldProcessor, type: :unit do
  let(:filter_conditions) { { module: :ticket } }
  let(:field_key) { :api_name }
  let(:field_value) { 'test_field' }
  let(:model_namespace) { 'Itil::ItTaskFormField' }
  let(:instance) do
    described_class.new(
      filter_conditions: filter_conditions,
      field_key: field_key,
      field_value: field_value,
      model_namespace: model_namespace
    )
  end

  let(:mock_processor) { double('Processor') }
  let(:mock_entity) { double('Entity') }

  describe 'MODULES_TO_CLASS_MAP' do
    it 'contains the correct mapping for Itil::ItTaskFormFieldChoice' do
      expect(described_class::MODULES_TO_CLASS_MAP['Itil::ItTaskFormFieldChoice']).to eq(
        'InstanceManagement::Modules::Utils::Formserv::TaskFormFieldChoice'
      )
    end

    it 'contains the correct mapping for Itil::ItTaskFormField' do
      expect(described_class::MODULES_TO_CLASS_MAP['Itil::ItTaskFormField']).to eq(
        'InstanceManagement::Modules::Utils::Formserv::Fields::TaskFormField'
      )
    end

    it 'is frozen' do
      expect(described_class::MODULES_TO_CLASS_MAP).to be_frozen
    end
  end

  describe '#initialize' do
    context 'when all parameters are provided' do
      it 'initializes with all attributes' do
        expect(instance.filter_conditions).to eq(filter_conditions)
        expect(instance.field_key).to eq(field_key)
        expect(instance.field_value).to eq(field_value)
        expect(instance.model_namespace).to eq(model_namespace)
      end
    end

    context 'when filter_conditions is not provided' do
      let(:instance_without_filter) do
        described_class.new(
          field_key: field_key,
          field_value: field_value,
          model_namespace: model_namespace
        )
      end

      it 'uses default empty hash for filter_conditions' do
        expect(instance_without_filter.filter_conditions).to eq({})
      end
    end

    context 'when filter_conditions is not a hash' do
      let(:filter_conditions) { nil }

      it 'keeps nil as nil' do
        expect(instance.filter_conditions).to be_nil
      end
    end

    context 'when filter_conditions is an array' do
      let(:filter_conditions) { [:module, :ticket] }

      it 'keeps array as array' do
        expect(instance.filter_conditions).to eq([:module, :ticket])
      end
    end

    context 'when filter_conditions is empty hash' do
      let(:filter_conditions) { {} }

      it 'initializes with empty filter_conditions' do
        expect(instance.filter_conditions).to eq({})
      end
    end

    context 'when field_value is nil' do
      let(:field_value) { nil }

      it 'initializes with nil field_value' do
        expect(instance.field_value).to be_nil
      end
    end

    context 'when field_value is a string' do
      let(:field_value) { 'test_value' }

      it 'initializes with string field_value' do
        expect(instance.field_value).to eq('test_value')
      end
    end

    context 'when field_value is an integer' do
      let(:field_value) { 123 }

      it 'initializes with integer field_value' do
        expect(instance.field_value).to eq(123)
      end
    end
  end

  describe 'attribute readers' do
    it 'provides read access to filter_conditions' do
      expect(instance.filter_conditions).to eq(filter_conditions)
    end

    it 'provides read access to field_key' do
      expect(instance.field_key).to eq(field_key)
    end

    it 'provides read access to field_value' do
      expect(instance.field_value).to eq(field_value)
    end

    it 'provides read access to model_namespace' do
      expect(instance.model_namespace).to eq(model_namespace)
    end

    it 'does not allow modification of filter_conditions' do
      expect { instance.filter_conditions = {} }.to raise_error(NoMethodError)
    end

    it 'does not allow modification of field_key' do
      expect { instance.field_key = :new_key }.to raise_error(NoMethodError)
    end

    it 'does not allow modification of field_value' do
      expect { instance.field_value = 'new_value' }.to raise_error(NoMethodError)
    end

    it 'does not allow modification of model_namespace' do
      expect { instance.model_namespace = 'New::Namespace' }.to raise_error(NoMethodError)
    end
  end

  describe '#processor_class' do
    context 'when model_namespace is Itil::ItTaskFormField' do
      let(:model_namespace) { 'Itil::ItTaskFormField' }

      it 'returns the correct processor class' do
        expect(instance.processor_class).to eq(
          InstanceManagement::Modules::Utils::Formserv::Fields::TaskFormField
        )
      end
    end

    context 'when model_namespace is Itil::ItTaskFormFieldChoice' do
      let(:model_namespace) { 'Itil::ItTaskFormFieldChoice' }

      it 'returns the correct processor class' do
        expect(instance.processor_class).to eq(
          InstanceManagement::Modules::Utils::Formserv::TaskFormFieldChoice
        )
      end
    end

    context 'when model_namespace is not mapped' do
      let(:model_namespace) { 'Unknown::Namespace' }

      it 'raises TypeError when trying to const_get nil' do
        expect { instance.processor_class }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when model_namespace is nil' do
      let(:model_namespace) { nil }

      it 'raises TypeError when trying to const_get nil' do
        expect { instance.processor_class }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when model_namespace is empty string' do
      let(:model_namespace) { '' }

      it 'raises TypeError when trying to const_get nil' do
        expect { instance.processor_class }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end
  end

  describe '#execute' do
    context 'when model_namespace is mapped' do
      context 'when model_namespace is Itil::ItTaskFormField' do
        let(:model_namespace) { 'Itil::ItTaskFormField' }

        it 'creates processor instance with correct parameters' do
          processor_class = InstanceManagement::Modules::Utils::Formserv::Fields::TaskFormField
          expect(processor_class).to receive(:new).with(
            filter_conditions: filter_conditions,
            field_key: field_key,
            field_value: field_value
          ).and_return(mock_processor)
          allow(mock_processor).to receive(:fetch_entity).and_return(mock_entity)
          instance.execute
        end

        it 'calls fetch_entity on processor instance' do
          allow(InstanceManagement::Modules::Utils::Formserv::Fields::TaskFormField).to receive(:new).and_return(mock_processor)
          expect(mock_processor).to receive(:fetch_entity).and_return(mock_entity)
          instance.execute
        end

        it 'returns the result from fetch_entity' do
          allow(InstanceManagement::Modules::Utils::Formserv::Fields::TaskFormField).to receive(:new).and_return(mock_processor)
          allow(mock_processor).to receive(:fetch_entity).and_return(mock_entity)
          result = instance.execute
          expect(result).to eq(mock_entity)
        end
      end

      context 'when model_namespace is Itil::ItTaskFormFieldChoice' do
        let(:model_namespace) { 'Itil::ItTaskFormFieldChoice' }

        it 'creates processor instance with correct parameters' do
          processor_class = InstanceManagement::Modules::Utils::Formserv::TaskFormFieldChoice
          expect(processor_class).to receive(:new).with(
            filter_conditions: filter_conditions,
            field_key: field_key,
            field_value: field_value
          ).and_return(mock_processor)
          allow(mock_processor).to receive(:fetch_entity).and_return(mock_entity)
          instance.execute
        end

        it 'calls fetch_entity on processor instance' do
          allow(InstanceManagement::Modules::Utils::Formserv::TaskFormFieldChoice).to receive(:new).and_return(mock_processor)
          expect(mock_processor).to receive(:fetch_entity).and_return(mock_entity)
          instance.execute
        end

        it 'returns the result from fetch_entity' do
          allow(InstanceManagement::Modules::Utils::Formserv::TaskFormFieldChoice).to receive(:new).and_return(mock_processor)
          allow(mock_processor).to receive(:fetch_entity).and_return(mock_entity)
          result = instance.execute
          expect(result).to eq(mock_entity)
        end
      end
    end

    context 'when model_namespace is not mapped' do
      let(:model_namespace) { 'Unknown::Namespace' }

      it 'raises TypeError when processor_class tries to const_get nil' do
        expect { instance.execute }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when model_namespace is nil' do
      let(:model_namespace) { nil }

      it 'raises TypeError when processor_class tries to const_get nil' do
        expect { instance.execute }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when model_namespace is empty string' do
      let(:model_namespace) { '' }

      it 'raises TypeError when processor_class tries to const_get nil' do
        expect { instance.execute }.to raise_error(TypeError, /no implicit conversion of nil into String/)
      end
    end

    context 'when fetch_entity returns nil' do
      let(:model_namespace) { 'Itil::ItTaskFormField' }

      it 'returns nil' do
        allow(InstanceManagement::Modules::Utils::Formserv::Fields::TaskFormField).to receive(:new).and_return(mock_processor)
        allow(mock_processor).to receive(:fetch_entity).and_return(nil)
        result = instance.execute
        expect(result).to be_nil
      end
    end

    context 'with different filter_conditions' do
      let(:filter_conditions) { { module: :change, workspace_id: 123 } }
      let(:model_namespace) { 'Itil::ItTaskFormField' }

      it 'passes filter_conditions to processor' do
        allow(InstanceManagement::Modules::Utils::Formserv::Fields::TaskFormField).to receive(:new).and_return(mock_processor)
        expect(InstanceManagement::Modules::Utils::Formserv::Fields::TaskFormField).to receive(:new).with(
          filter_conditions: filter_conditions,
          field_key: field_key,
          field_value: field_value
        )
        allow(mock_processor).to receive(:fetch_entity).and_return(mock_entity)
        instance.execute
      end
    end
  end
end
