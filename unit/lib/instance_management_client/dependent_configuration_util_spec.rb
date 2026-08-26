# frozen_string_literal: true

module InstanceManagementClient
  module ConfigurationUtil
  end
end

require "#{ROOT}/lib/instance_management_client/dependent_configuration_util"

RSpec.describe InstanceManagementClient::DependentConfigurationUtil, type: :unit do
  let(:test_class) do
    Class.new do
      include InstanceManagementClient::DependentConfigurationUtil
    end
  end

  let(:instance) { test_class.new }
  subject { instance }

  let(:dependency) do
    {
      module_type: 'TestModuleConfiguration',
      entity_type: 'Itil::ItTaskFormFieldChoice',
      entity_id: '123',
      filter_conditions: {
        field_id: 456,
        field_api_name: 'status'
      },
      workspace_id: 789
    }
  end

  let(:mock_formserv_processor) { instance_double('InstanceManagement::Modules::Utils::FormservFieldProcessor') }
  let(:mock_entity) { instance_double('Itil::ItTaskFormFieldChoice', id: 123) }
  let(:mock_model) { class_double('Itil::Department') }
  let(:mock_relation) { double('ActiveRecord::Relation') }

  before do
    stub_const('Rails', double('Rails', logger: double('Logger', info: nil, error: nil)))
    stub_const('InstanceManagement::Modules::Utils::FormservFieldProcessor', Class.new)
  end

  describe '#fetch_entity' do
    context 'when dependency is a formserv module' do
      before do
        stub_const('InstanceManagement::Constants::FORMSERV_MODELS', ['Itil::ItTaskFormFieldChoice', 'Itil::ItTaskFormField'])
        stub_const('InstanceManagement::Constants::FORMSERV_CHOICE_PARENT_MAP', {
          'Itil::ItTaskFormFieldChoice' => 'Itil::ItTaskFormField'
        })
        allow(InstanceManagement::Modules::Utils::FormservFieldProcessor).to receive(:new).and_return(mock_formserv_processor)
        allow(mock_formserv_processor).to receive(:execute).and_return(mock_entity)
      end

      it 'creates FormservFieldProcessor with correct parameters' do
        instance.send(:fetch_entity, dependency)

        expect(InstanceManagement::Modules::Utils::FormservFieldProcessor).to have_received(:new).with(
          field_key: :id,
          field_value: 456,
          model_namespace: 'Itil::ItTaskFormField',
          filter_conditions: dependency[:filter_conditions]
        )
      end

      it 'calls execute on FormservFieldProcessor and returns the result' do
        result = instance.send(:fetch_entity, dependency)

        expect(mock_formserv_processor).to have_received(:execute)
        expect(result).to eq(mock_entity)
      end

      it 'uses formserv_model_namespace to determine model_namespace' do
        allow(instance).to receive(:formserv_model_namespace).and_return('CustomNamespace')
        instance.send(:fetch_entity, dependency)

        expect(InstanceManagement::Modules::Utils::FormservFieldProcessor).to have_received(:new).with(
          hash_including(model_namespace: 'CustomNamespace')
        )
      end

      context 'when filter_conditions is missing' do
        let(:dependency_without_filter) do
          {
            module_type: 'TestModuleConfiguration',
            entity_type: 'Itil::ItTaskFormFieldChoice',
            entity_id: '123',
            workspace_id: 789
          }
        end

        it 'raises an error when filter_conditions is nil' do
          expect do
            instance.send(:fetch_entity, dependency_without_filter)
          end.to raise_error(NoMethodError)
        end
      end
    end

    context 'when dependency is not a formserv module' do
      let(:entity_type_string) { +'Itil::Department' }

      let(:dependency) do
        {
          module_type: 'TestModuleConfiguration',
          entity_type: entity_type_string,
          entity_id: '123',
          workspace_id: 789
        }
      end

      let(:mock_entity) { instance_double('Itil::Department', id: 123) }

      before do
        stub_const('InstanceManagement::Constants::FORMSERV_MODELS', ['Itil::ItTaskFormFieldChoice', 'Itil::ItTaskFormField'])
        stub_const('Itil::Department', mock_model)
        allow(entity_type_string).to receive(:constantize).and_return(mock_model)
        allow(mock_model).to receive(:where).and_return(mock_relation)
        allow(mock_relation).to receive(:limit).and_return(mock_relation)
        allow(mock_relation).to receive(:first).and_return(mock_entity)
      end

      it 'uses constantize to get the model class' do
        result = instance.send(:fetch_entity, dependency)

        expect(mock_model).to have_received(:where).with('id' => '123')
        expect(mock_relation).to have_received(:limit).with(1)
        expect(result).to eq(mock_entity)
      end

      it 'returns nil when entity is not found' do
        allow(mock_relation).to receive(:first).and_return(nil)

        result = instance.send(:fetch_entity, dependency)

        expect(result).to be_nil
      end
    end
  end

  describe '#formserv_model_namespace' do
    context 'when entity_type exists in FORMSERV_CHOICE_PARENT_MAP' do
      let(:dependency) do
        {
          entity_type: 'Itil::ItTaskFormFieldChoice'
        }
      end

      before do
        stub_const('InstanceManagement::Constants::FORMSERV_CHOICE_PARENT_MAP', {
          'Itil::ItTaskFormFieldChoice' => 'Itil::ItTaskFormField'
        })
      end

      it 'returns the mapped parent namespace' do
        result = instance.send(:formserv_model_namespace, dependency)
        expect(result).to eq('Itil::ItTaskFormField')
      end
    end

    context 'when entity_type does not exist in FORMSERV_CHOICE_PARENT_MAP' do
      let(:dependency) do
        {
          entity_type: 'Itil::ItTaskFormField'
        }
      end

      before do
        stub_const('InstanceManagement::Constants::FORMSERV_CHOICE_PARENT_MAP', {
          'Itil::ItTaskFormFieldChoice' => 'Itil::ItTaskFormField'
        })
      end

      it 'returns the entity_type itself' do
        result = instance.send(:formserv_model_namespace, dependency)
        expect(result).to eq('Itil::ItTaskFormField')
      end
    end

    context 'when FORMSERV_CHOICE_PARENT_MAP is empty' do
      let(:dependency) do
        {
          entity_type: 'Itil::ItTaskFormFieldChoice'
        }
      end

      before do
        stub_const('InstanceManagement::Constants::FORMSERV_CHOICE_PARENT_MAP', {})
      end

      it 'returns the entity_type itself' do
        result = instance.send(:formserv_model_namespace, dependency)
        expect(result).to eq('Itil::ItTaskFormFieldChoice')
      end
    end

    context 'when FORMSERV_CHOICE_PARENT_MAP returns nil for entity_type' do
      let(:dependency) do
        {
          entity_type: 'Itil::UnknownModel'
        }
      end

      before do
        stub_const('InstanceManagement::Constants::FORMSERV_CHOICE_PARENT_MAP', {
          'Itil::ItTaskFormFieldChoice' => 'Itil::ItTaskFormField'
        })
      end

      it 'returns the entity_type itself' do
        result = instance.send(:formserv_model_namespace, dependency)
        expect(result).to eq('Itil::UnknownModel')
      end
    end
  end

  describe '#formserv_modules?' do
    context 'when entity_type is in FORMSERV_MODELS' do
      before do
        stub_const('InstanceManagement::Constants::FORMSERV_MODELS', ['Itil::ItTaskFormFieldChoice', 'Itil::ItTaskFormField'])
      end

      it 'returns true for Itil::ItTaskFormFieldChoice' do
        dependency = { entity_type: 'Itil::ItTaskFormFieldChoice' }
        result = instance.send(:formserv_modules?, dependency)
        expect(result).to be true
      end

      it 'returns true for Itil::ItTaskFormField' do
        dependency = { entity_type: 'Itil::ItTaskFormField' }
        result = instance.send(:formserv_modules?, dependency)
        expect(result).to be true
      end
    end

    context 'when entity_type is not in FORMSERV_MODELS' do
      before do
        stub_const('InstanceManagement::Constants::FORMSERV_MODELS', ['Itil::ItTaskFormFieldChoice', 'Itil::ItTaskFormField'])
      end

      it 'returns false for Itil::Department' do
        dependency = { entity_type: 'Itil::Department' }
        result = instance.send(:formserv_modules?, dependency)
        expect(result).to be false
      end

      it 'returns false for unknown entity type' do
        dependency = { entity_type: 'Itil::UnknownModel' }
        result = instance.send(:formserv_modules?, dependency)
        expect(result).to be false
      end
    end

    context 'when FORMSERV_MODELS is empty' do
      before do
        stub_const('InstanceManagement::Constants::FORMSERV_MODELS', [])
      end

      it 'returns false for any entity type' do
        dependency = { entity_type: 'Itil::ItTaskFormFieldChoice' }
        result = instance.send(:formserv_modules?, dependency)
        expect(result).to be false
      end
    end
  end

  describe '#sdk_params_body' do
    before do
      stub_const('Account', Class.new)
      stub_const('User', Class.new)
      allow(Account).to receive(:current).and_return(double('Account', id: 7))
      allow(User).to receive(:current).and_return(double('User', id: 42))
    end

    context 'when workspace_id is present on the dependency' do
      let(:dependency) { { entity_type: 'ChecklistTemplate', entity_id: 1, workspace_id: 5 } }

      it 'includes workspace_id in the params sent to the SDK' do
        result = subject.send(:sdk_params_body, dependency)
        expect(result[:user_id]).to eq(42)
        expect(result[:account_id]).to eq(7)
        expect(result[:mod_namespace]).to eq('ChecklistTemplate')
        expect(result[:find_by]).to eq('id')
        expect(result[:value]).to eq(1)
        expect(result[:workspace_id]).to eq(5)
      end
    end

    context 'when workspace_id is absent (nil) on the dependency' do
      let(:dependency) { { entity_type: 'ChecklistTemplate', entity_id: 1, workspace_id: nil } }

      it 'passes workspace_id as nil in the SDK params' do
        result = subject.send(:sdk_params_body, dependency)
        expect(result).to have_key(:workspace_id)
        expect(result[:workspace_id]).to be_nil
      end
    end

    context 'when User.current is nil' do
      let(:dependency) { { entity_type: 'ChecklistTemplate', entity_id: 1, workspace_id: 5 } }

      it 'sends nil user_id (current implementation uses safe navigation)' do
        allow(User).to receive(:current).and_return(nil)
        result = subject.send(:sdk_params_body, dependency)
        expect(result[:user_id]).to be_nil
      end
    end
  end
end
