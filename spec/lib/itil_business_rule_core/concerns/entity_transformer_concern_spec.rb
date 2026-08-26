# frozen_string_literal: true

RSpec.describe ItilBusinessRuleCore::Concerns::EntityTransformerConcern, type: :concern do
  # Create a test class that includes the concern
  let(:test_class) do
    Class.new do
      include ItilBusinessRuleCore::Concerns::EntityTransformerConcern

      def initialize(entity)
        @entity = entity
      end

      def extractable_fields
        [:name, :status, :custom_field]
      end

      def current_entity
        @entity
      end

      def name
        @entity[:name]
      end

      def status
        @entity[:status]
      end

      def custom_field
        @entity[:custom_field]
      end

      def respond_to_missing?(method_name, include_private = false)
        @entity.key?(method_name) || super
      end

      def method_missing(method_name, *args)
        if @entity.key?(method_name)
          @entity[method_name]
        else
          super
        end
      end

      private

      def safe_send(method_name)
        if respond_to?(method_name, true)
          send(method_name)
        elsif @entity.key?(method_name)
          @entity[method_name]
        end
      end
    end
  end

  describe '#as_json' do
    it 'returns attributes hash' do
      entity = { name: 'Test', status: 1, custom_field: 'value' }
      transformer = test_class.new(entity)

      result = transformer.as_json

      expect(result).to be_a(Hash)
    end
  end

  describe '#attributes' do
    it 'builds attributes from extractable fields' do
      entity = { name: 'Test', status: 1, custom_field: 'value' }
      transformer = test_class.new(entity)

      result = transformer.send(:attributes)

      expect(result).to be_a(Hash)
      expect(result.keys).to include('name', 'status', 'custom_field')
    end
  end

  describe '#extract_field_value' do
    let(:transformer) { test_class.new({}) }

    context 'when current_entity is nil' do
      let(:transformer) do
        Class.new do
          include ItilBusinessRuleCore::Concerns::EntityTransformerConcern

          def extractable_fields
            [:name]
          end

          def current_entity
            nil
          end
        end.new
      end

      it 'returns nil early' do
        result = {}
        transformer.send(:extract_field_value, :name, result)

        expect(result).to be_empty
      end
    end

    context 'when respond_to? returns true' do
      it 'calls safe_send' do
        entity = { name: 'Test', status: 1 }
        transformer = test_class.new(entity)

        result = {}
        transformer.send(:extract_field_value, :name, result)

        expect(result['name']).to eq('Test')
      end
    end

    context 'when respond_to? returns false' do
      it 'calls current_entity.try' do
        entity = { custom_field: 'value' }
        transformer = test_class.new(entity)
        allow(transformer).to receive(:respond_to?).with(:custom_field, true).and_return(false)
        allow(entity).to receive(:try).with(:custom_field).and_return('value')

        result = {}
        transformer.send(:extract_field_value, :custom_field, result)

        expect(result['custom_field']).to eq('value')
      end
    end
  end

  describe '#extractable_fields' do
    it 'raises NoMethodError when not implemented' do
      transformer = Class.new { include ItilBusinessRuleCore::Concerns::EntityTransformerConcern }.new

      expect do
        transformer.send(:extractable_fields)
      end.to raise_error(NoMethodError, 'Subclass must define #extractable_fields')
    end
  end

  describe '#current_entity' do
    it 'raises NoMethodError when not implemented' do
      transformer = Class.new { include ItilBusinessRuleCore::Concerns::EntityTransformerConcern }.new

      expect do
        transformer.send(:current_entity)
      end.to raise_error(NoMethodError, 'Subclass must define #current_entity')
    end
  end
end
