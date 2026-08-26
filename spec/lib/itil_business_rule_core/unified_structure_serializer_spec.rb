# frozen_string_literal: true

RSpec.describe ItilBusinessRuleCore::UnifiedStructureSerializer, type: :service do
  describe '#entity_serializer' do
    it 'raises NotImplementedError' do
      serializer = described_class.new(double('Entity'), {}, double('User'))
      expect do
        serializer.send(:entity_serializer)
      end.to raise_error(NotImplementedError, 'Subclass must implement #entity_serializer')
    end
  end

  describe '#request_params_serializer' do
    it 'raises NotImplementedError' do
      serializer = described_class.new(double('Entity'), {}, double('User'))
      expect do
        serializer.send(:request_params_serializer)
      end.to raise_error(NotImplementedError, 'Subclass must implement #request_params_serializer')
    end
  end

  describe '#meta_info_serializer' do
    it 'raises NotImplementedError' do
      serializer = described_class.new(double('Entity'), {}, double('User'))
      expect do
        serializer.send(:meta_info_serializer)
      end.to raise_error(NotImplementedError, 'Subclass must implement #meta_info_serializer')
    end
  end
end
