# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ExportTransformer::ApplicationExport do
    let(:entry) do
      {
       content: {
        type: :application_export,
        changes: {
         columns: [
          { name: 'name', is_default: true },
          { label: 'Custom Column', is_default: false }
         ],
         filter_view: { is_additional_filter_applied: true }
        }
       }
      }
    end
    let(:options) { {} }
    let(:application_export) { described_class.new(entry, options) }
    let(:headers) { [{ value: 'name', label: 'Name' }] }
    let(:changes) { {} }

    before do
      allow(Software::SoftwareExportUtils).to receive(:application_csv_headers).and_return(headers)
      allow(CustomTranslate).to receive(:label).with('Custom Column').and_return('Custom Column (Translated)')
    end

    describe '#name_to_translations_map' do
      it 'returns a map of headers to their translations' do
        result = application_export.name_to_translations_map(headers)
        expect(result).to eq({ 'name' => 'Name' })
      end
    end

    describe '#source' do
      it 'returns "application"' do
        expect(application_export.source).to eq('application')
      end
    end

    describe '#object_name' do
      it 'returns the translated object name' do
        expect(application_export.object_name({})).to eq('Software Export')
      end
    end

    describe '#translated_column_labels' do
      it 'returns translated column labels' do
        result = application_export.translated_column_labels
        expect(result).to eq(['Name', 'Custom Column (Translated)'])
      end
    end

    describe '#humanized_details_header' do
      it 'returns view name with additional filters' do
        result = application_export.humanized_details_header
        expect(result).to eq(['Requested software export with filters applied'])
      end

      it 'returns view name when filter view is not present' do
        entry[:content][:changes][:filter_view] = false
        result = application_export.humanized_details_header
        expect(result).to eq(['Requested software export'])
      end

      it 'returns view name without additional filters' do
        entry[:content][:changes][:filter_view][:is_additional_filter_applied] = false
        result = application_export.humanized_details_header
        expect(result).to eq(['Requested software export'])
      end

    end
  end
