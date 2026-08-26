# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ReferenceForm::SharedField do
  describe 'transform' do
    let(:entry) { { content: { properties: { module_id: FormService::Constants::FORM_MODULES[:service_catalog_reference_form] } } } }
    let(:options) { { some_option: 'value' } }
    let(:transformer_class) { class_double('TransformerClass').as_stubbed_const }
    let(:transformer_instance) { instance_double('TransformerClass') } # Mocking the instance of the class

    before do
      allow(AuditLog::Transformers::ReferenceForm::SharedFieldRegistry).to receive(:get_module_transformer_class).and_return(transformer_class)
      allow(transformer_class).to receive(:new).and_return(transformer_instance)
      allow(transformer_instance).to receive(:transform)
    end

    it 'fetches the transformer class and raises error if none is found' do
      allow(AuditLog::Transformers::ReferenceForm::SharedFieldRegistry).to receive(:get_module_transformer_class).and_return(nil)

      expect do
        described_class.new(entry, options).transform
      end.to raise_error(RuntimeError, "No transformer found for the given module id: #{entry[:content][:properties][:module_id]}")
    end

    it 'instantiates the transformer class and calls transform' do
      # Setting expectations for the `.new` method
      expect(transformer_class).to receive(:new).with(entry, options).and_return(transformer_instance)

      # Setting expectations for the `.transform` method on the instance
      expect(transformer_instance).to receive(:transform)

      # Running the actual code
      transformer = described_class.new(entry, options)
      transformer.transform
    end
  end
end
