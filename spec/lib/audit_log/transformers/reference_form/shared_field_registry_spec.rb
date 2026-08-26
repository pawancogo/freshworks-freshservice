# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ReferenceForm::SharedFieldRegistry do
  describe 'should fetch registered service' do
    it 'fetches service when the registration is present' do
      service = described_class.get_module_transformer_class(FormService::Constants::FORM_MODULES[:service_catalog_reference_form])
      expect(service).to eq(AuditLog::Transformers::ReferenceForm::BaseSharedField)
    end

    it 'fetches service when the registration is not present' do
      service = described_class.get_module_transformer_class(:test_source)
      expect(service).to eq(nil)
    end
  end
end
