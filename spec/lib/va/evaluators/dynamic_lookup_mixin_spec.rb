# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Va::Evaluators::DynamicLookupMixin, type: :unit do
  let(:test_class) do
    Class.new do
      include Va::Evaluators::DynamicLookupMixin
    end
  end

  let(:instance) { test_class.new }

  before do
    # Stub the frozen constant with a non-frozen version
    stub_const('Va::Evaluators::ObjectTypeRegistry::EVALUATOR_MAP', {
      assets: test_class,
      requesters: Class.new,
      agents: Class.new
    }.with_indifferent_access)

    # Mock LOOKUP_SOURCE
    allow(instance).to receive(:LOOKUP_SOURCE).and_return([
      { name: :asset, mod: 'Cmdb::ConfigItem' },
      { name: :requester, mod: 'User' },
      { name: :agent, mod: 'User' }
    ])
  end

  describe '#evaluate_object_type' do
    it 'returns pluralized object type for known evaluator' do
      allow(instance).to receive(:lookup_name_for_evaluator).and_return(:asset)
      allow(instance).to receive(:lookup_source_for_name).with(:asset).and_return({ name: :asset, mod: 'Cmdb::ConfigItem' })

      result = instance.evaluate_object_type

      expect(result).to eq('assets')
    end

    it 'returns default object type when lookup name is nil' do
      allow(instance).to receive(:lookup_name_for_evaluator).and_return(nil)

      result = instance.evaluate_object_type

      expect(result).to eq('objects')
    end

    it 'returns default object type when lookup source is nil' do
      allow(instance).to receive(:lookup_name_for_evaluator).and_return(:unknown)
      allow(instance).to receive(:lookup_source_for_name).with(:unknown).and_return(nil)

      result = instance.evaluate_object_type

      expect(result).to eq('objects')
    end

    it 'pluralizes the name from lookup source' do
      allow(instance).to receive(:lookup_name_for_evaluator).and_return(:requester)
      allow(instance).to receive(:lookup_source_for_name).with(:requester).and_return({ name: :requester, mod: 'User' })

      result = instance.evaluate_object_type

      expect(result).to eq('requesters')
    end
  end

  describe '#evaluate_model_name' do
    it 'returns model name for known evaluator' do
      allow(instance).to receive(:lookup_name_for_evaluator).and_return(:asset)
      allow(instance).to receive(:lookup_source_for_name).with(:asset).and_return({ name: :asset, mod: 'Cmdb::ConfigItem' })

      result = instance.evaluate_model_name

      expect(result).to eq('Cmdb::ConfigItem')
    end

    it 'returns default model name when lookup name is nil' do
      allow(instance).to receive(:lookup_name_for_evaluator).and_return(nil)

      result = instance.evaluate_model_name

      expect(result).to eq('Object')
    end

    it 'returns default model name when lookup source is nil' do
      allow(instance).to receive(:lookup_name_for_evaluator).and_return(:unknown)
      allow(instance).to receive(:lookup_source_for_name).with(:unknown).and_return(nil)

      result = instance.evaluate_model_name

      expect(result).to eq('Object')
    end
  end

  describe '#lookup_name_for_evaluator' do
    it 'returns singularized lookup name' do
      allow(instance).to receive(:find_object_type_for_evaluator_class).and_return('assets')

      result = instance.send(:lookup_name_for_evaluator)

      expect(result).to eq(:asset)
    end

    it 'returns nil when object type is nil' do
      allow(instance).to receive(:find_object_type_for_evaluator_class).and_return(nil)

      result = instance.send(:lookup_name_for_evaluator)

      expect(result).to be_nil
    end
  end

  describe '#find_object_type_for_evaluator_class' do
    it 'finds object type for current evaluator class' do
      allow(Va::Evaluators::ObjectTypeRegistry::EVALUATOR_MAP).to receive(:find).and_return(['assets', test_class])

      result = instance.send(:find_object_type_for_evaluator_class)

      expect(result).to eq('assets')
    end

    it 'returns nil when evaluator class not found' do
      allow(Va::Evaluators::ObjectTypeRegistry::EVALUATOR_MAP).to receive(:find).and_return(nil)

      result = instance.send(:find_object_type_for_evaluator_class)

      expect(result).to be_nil
    end
  end

  describe '#lookup_source_for_name' do
    it 'finds lookup source for given name' do
      allow(instance).to receive(:LOOKUP_SOURCE).and_return([
        { name: :asset, mod: 'Cmdb::ConfigItem' },
        { name: :requester, mod: 'User' }
      ])

      result = instance.send(:lookup_source_for_name, :asset)

      expect(result).to include({ name: :asset, mod: 'Cmdb::ConfigItem' })
    end

    it 'returns nil when lookup source not found' do
      allow(instance).to receive(:LOOKUP_SOURCE).and_return([
        { name: :asset, mod: 'Cmdb::ConfigItem' }
      ])

      result = instance.send(:lookup_source_for_name, :unknown)

      expect(result).to be_nil
    end
  end

  describe '#default_object_type' do
    it 'returns default object type and logs warning' do
      allow(Rails.logger).to receive(:warn)

      result = instance.send(:default_object_type)

      expect(result).to eq('objects')
      expect(Rails.logger).to have_received(:warn).with("[DYNAMIC_LOOKUP_MIXIN] Using default object type for #{test_class.name}")
    end
  end

  describe '#default_model_name' do
    it 'returns default model name and logs warning' do
      allow(Rails.logger).to receive(:warn)

      result = instance.send(:default_model_name)

      expect(result).to eq('Object')
      expect(Rails.logger).to have_received(:warn).with("[DYNAMIC_LOOKUP_MIXIN] Using default model name for #{test_class.name}")
    end
  end

  describe 'integration' do
    it 'works end-to-end for asset evaluator' do
      allow(Va::Evaluators::ObjectTypeRegistry::EVALUATOR_MAP).to receive(:find).and_return(['assets', test_class])
      allow(instance).to receive(:LOOKUP_SOURCE).and_return([
        { name: :asset, mod: 'Cmdb::ConfigItem' }
      ])

      object_type = instance.evaluate_object_type
      model_name = instance.evaluate_model_name

      expect(object_type).to eq('assets')
      expect(model_name).to eq('Cmdb::ConfigItem')
    end

    it 'works end-to-end for requester evaluator' do
      allow(Va::Evaluators::ObjectTypeRegistry::EVALUATOR_MAP).to receive(:find).and_return(['requesters', test_class])
      allow(instance).to receive(:LOOKUP_SOURCE).and_return([
        { name: :requester, mod: 'User' }
      ])

      object_type = instance.evaluate_object_type
      model_name = instance.evaluate_model_name

      expect(object_type).to eq('requesters')
      expect(model_name).to eq('User')
    end
  end
end
