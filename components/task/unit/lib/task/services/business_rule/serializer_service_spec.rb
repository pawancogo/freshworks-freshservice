# frozen_string_literal: true

module ItilBusinessRuleCore
  class UnifiedStructureSerializer
    attr_reader :entity, :params, :options

    def initialize(entity, params, current_user, options = {})
      @entity = entity
      @params = params
      @options = options
    end

    def execute
      serialize_meta_info
    end

    def modified_entity
      serialize_request_params
      {}
    end

    private

    def serialize_request_params
      request_params_serializer.as_json
    end

    def serialize_meta_info
      meta_info_serializer.meta_info
    end
  end
end

require "#{ROOT}/components/task/lib/task/services/business_rule/serializer_service.rb"

RSpec.describe Task::Services::BusinessRule::SerializerService, type: :unit do
  let(:entity) { double('Entity') }
  let(:params) { {} }
  let(:current_user) { double('User') }
  let(:options) { {} }
  let(:service) { described_class.new(entity, params, current_user, options) }

  let(:entity_serializer_class) { class_double('Task::Services::BusinessRule::Serializers::EntitySerializer') }
  let(:params_serializer_class) { class_double('Task::Services::BusinessRule::Serializers::ParamsSerializer') }
  let(:meta_info_serializer_class) { class_double('Task::Services::BusinessRule::Serializers::MetaInfoSerializer') }
  let(:entity_serializer_instance) { double('Task::Services::BusinessRule::Serializers::EntitySerializer') }
  let(:params_serializer_instance) { double('Task::Services::BusinessRule::Serializers::ParamsSerializer') }
  let(:meta_info_serializer_instance) { double('Task::Services::BusinessRule::Serializers::MetaInfoSerializer') }

  before do
    stub_const('Task::Services::BusinessRule::Serializers::EntitySerializer', entity_serializer_class)
    stub_const('Task::Services::BusinessRule::Serializers::ParamsSerializer', params_serializer_class)
    stub_const('Task::Services::BusinessRule::Serializers::MetaInfoSerializer', meta_info_serializer_class)

    allow(entity_serializer_class).to receive(:new).and_return(entity_serializer_instance)
    allow(params_serializer_class).to receive(:new).and_return(params_serializer_instance)
    allow(meta_info_serializer_class).to receive(:new).and_return(meta_info_serializer_instance)
    allow(entity_serializer_instance).to receive(:as_json).and_return({})
    allow(params_serializer_instance).to receive(:as_json).and_return({})
    allow(meta_info_serializer_instance).to receive(:meta_info).and_return({})
  end

  describe '#request_params_serializer' do
    it 'instantiates ParamsSerializer with params and options' do
      service.send(:modified_entity)

      expect(params_serializer_class).to have_received(:new).with(
        params: params,
        options: options
      )
    end

    it 'calls request_params_serializer when modified_entity is called' do
      allow(service).to receive(:request_params_serializer).and_return(params_serializer_instance)
      allow(params_serializer_instance).to receive(:as_json).and_return({})

      service.send(:modified_entity)

      expect(service).to have_received(:request_params_serializer)
    end
  end

  describe '#meta_info_serializer' do
    it 'instantiates MetaInfoSerializer with modified_entity and options' do
      modified_entity_hash = { 'id' => 1 }
      allow(service).to receive(:modified_entity).and_return(modified_entity_hash)

      service.execute

      expect(meta_info_serializer_class).to have_received(:new).with(
        entity: modified_entity_hash,
        options: options
      )
    end

    it 'calls meta_info_serializer when execute is called' do
      allow(service).to receive(:modified_entity).and_return({})
      allow(service).to receive(:meta_info_serializer).and_return(meta_info_serializer_instance)
      allow(meta_info_serializer_instance).to receive(:meta_info).and_return({})

      service.execute

      expect(service).to have_received(:meta_info_serializer)
    end
  end
end
