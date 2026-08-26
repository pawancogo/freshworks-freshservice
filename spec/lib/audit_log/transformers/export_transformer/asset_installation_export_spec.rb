# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ExportTransformer::AssetInstallationExport do
    let(:entry) do
      {
       content: {
        type: :asset_installation_export,
        changes: {
         columns: [
          { name: 'name', is_default: true }
         ],
         filter_view: { name: 'Asset 1' },
         asset: { id: 1, name: 'Asset 1' }
        }
       }
      }
    end
    let(:options) { {} }
    let(:asset_installation_export) { described_class.new(entry, options) }
    let(:headers) { [{ value: 'name', label: 'Name' }] }

    before do
      allow(Software::SoftwareExportUtils).to receive(:asset_installation_csv_headers).and_return(headers)
    end

    describe '#name_to_translations_map' do
      it 'returns a map of headers to their translations' do
        result = asset_installation_export.name_to_translations_map(headers)
        expect(result).to eq({ 'name' => 'Name' })
      end
    end

    describe '#source' do
      it 'returns "asset_installation"' do
        expect(asset_installation_export.source).to eq('asset_installation')
      end
    end

    describe '#object_name' do
      it 'returns the translated object name' do
        expect(asset_installation_export.object_name({})).to eq('Software Installation Export')
      end
    end

    describe '#translated_column_labels' do
      it 'returns translated column labels' do
        result = asset_installation_export.translated_column_labels
        expect(result).to eq(['Name'])
      end
    end

    describe '#humanized_asset_name' do
      it 'returns the humanized view name with additional filters' do
        result = asset_installation_export.humanized_asset_name
        expect(result).to eq(['<strong>Asset name:</strong> Asset 1'])
      end
    end

    describe '#humanize_data_export_create_changes' do
      it 'aggregates the humanized changes from the base class and adds view and filter changes' do
        allow_any_instance_of(AuditLog::Transformers::ExportTransformer::BaseExport)
         .to receive(:humanize_data_export_create_changes)
              .and_return(['Base Export Change'])
        allow(asset_installation_export).to receive(:humanized_asset_name).and_return(nil)
        allow(asset_installation_export).to receive(:humanized_asset_name).and_return('View Name Change')

        result = asset_installation_export.humanize_data_export_create_changes
        expect(result).to eq(['Base Export Change', nil, 'View Name Change'])
      end
    end
  end
