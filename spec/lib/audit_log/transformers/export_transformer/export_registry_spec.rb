# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ExportTransformer::ExportRegistry do
  describe 'should fetch registered service' do
    it 'fetches service when the registration is present' do
      service = described_class.get_export_transformer_class(DataExport::EXPORT_TYPE[:ticket])
      expect(service).to eq(AuditLog::Transformers::ExportTransformer::TicketExport)
    end

    it 'fetches service for agent export when the registration is present' do
      service = described_class.get_export_transformer_class(DataExport::EXPORT_TYPE[:agent])
      expect(service).to eq(AuditLog::Transformers::ExportTransformer::AgentExport)
    end
    it 'fetches service for requester export when the registration is present' do
      service = described_class.get_export_transformer_class(DataExport::EXPORT_TYPE[:contact])
      expect(service).to eq(AuditLog::Transformers::ExportTransformer::RequesterExport)
    end

    it 'fetches service when the registration is present' do
      service = described_class.get_export_transformer_class(DataExport::EXPORT_TYPE[:ci])
      expect(service).to eq(AuditLog::Transformers::ExportTransformer::AssetExport)
    end

    it 'fetches service when the registration is present' do
      service = described_class.get_export_transformer_class(DataExport::EXPORT_TYPE[:application])
      expect(service).to eq(AuditLog::Transformers::ExportTransformer::ApplicationExport)
    end

    it 'fetches service when the registration is present' do
      service = described_class.get_export_transformer_class(DataExport::EXPORT_TYPE[:application_installation])
      expect(service).to eq(AuditLog::Transformers::ExportTransformer::ApplicationInstallationExport)
    end

    it 'fetches service when the registration is present' do
      service = described_class.get_export_transformer_class(DataExport::EXPORT_TYPE[:application_user])
      expect(service).to eq(AuditLog::Transformers::ExportTransformer::ApplicationUserExport)
    end

    it 'fetches service when the registration is present' do
      service = described_class.get_export_transformer_class(DataExport::EXPORT_TYPE[:asset_installation])
      expect(service).to eq(AuditLog::Transformers::ExportTransformer::AssetInstallationExport)
    end

    it 'fetches service when the registration is not present' do
      service = described_class.get_export_transformer_class(:test_source)
      expect(service).to eq(nil)
    end
  end
end
