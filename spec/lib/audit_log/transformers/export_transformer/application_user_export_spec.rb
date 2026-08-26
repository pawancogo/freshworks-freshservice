# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ExportTransformer::ApplicationUserExport do
    let(:entry) do
      {
       content: {
        type: :application_user_export,
        changes: {
         columns: [
          { name: 'name', is_default: true }
         ],
         filter_view: { name: 'View 1', is_additional_filter_applied: true },
         software: { id: 1, name: 'Software 1' }
        }
       }
      }
    end
    let(:options) { {} }
    let(:application_user_export) { described_class.new(entry, options) }
    let(:headers) { [{ value: 'name', label: 'Name' }] }

    before do
      allow(Software::SoftwareExportUtils).to receive(:application_user_csv_headers).and_return(headers)
    end

    describe '#name_to_translations_map' do
      it 'returns a map of headers to their translations' do
        result = application_user_export.name_to_translations_map(headers)
        expect(result).to eq({ 'name' => 'Name' })
      end
    end

    describe '#source' do
      it 'returns "application_user"' do
        expect(application_user_export.source).to eq('application_user')
      end
    end

    describe '#object_name' do
      it 'returns the translated object name' do
        expect(application_user_export.object_name({})).to eq('Software User Export')
      end
    end

    describe '#get_user_additional_fields_headers' do
      it 'returns empty result when software is is not present' do
          entry[:content][:changes][:software] = {}
          allow_any_instance_of(Cmdb::Application).to receive(:find_by).with(id: '').and_return(nil)

          expect(application_user_export.get_user_additional_fields_headers).to eq([])
        end

      it 'returns nil' do
          allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return([])

          expect(application_user_export.get_user_additional_fields_headers).to eq([])
        end

      it 'returns microsoft office 365 related headers' do
          allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return('microsoft 365')

          microsoft_csv_headers = %w('Header1' 'Header2')
          allow(Software::SoftwareExportUtils).to receive(:microsoft_365_application_user_csv_headers).and_return(microsoft_csv_headers)

          expect(application_user_export.get_user_additional_fields_headers).to eq(microsoft_csv_headers)
        end

      it 'returns application headers' do
          allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return('SAAS')

          application_headers = [{ value: 'Header1' }, { value: 'Header2' }]
          allow(Software::SoftwareExportUtils).to receive(:application_user_additional_fields_csv_headers).with('SAAS').and_return(application_headers)

          expect(application_user_export.get_user_additional_fields_headers).to eq(application_headers)
        end
    end

    describe '#translated_column_labels' do
      it 'returns translated column labels' do
        result = application_user_export.translated_column_labels
        expect(result).to eq(['Name'])
      end
    end

    describe '#humanized_software_name' do
      it 'returns the humanized view name with additional filters' do
        result = application_user_export.humanized_software_name
        expect(result).to eq(['<strong>Software name:</strong> Software 1'])
      end
    end

    describe '#humanized_view_name_changes' do
      it 'returns the humanized view name with additional filters' do
        result = application_user_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> All Users'])
      end
    end

    describe '#humanize_data_export_create_changes' do
      it 'aggregates the humanized changes from the base class and adds view and filter changes' do
        allow_any_instance_of(AuditLog::Transformers::ExportTransformer::BaseExport)
         .to receive(:humanize_data_export_create_changes)
              .and_return(['Base Export Change'])
        allow(application_user_export).to receive(:humanized_view_name_changes).and_return('All Users')
        allow(application_user_export).to receive(:humanized_software_name).and_return('View Name Change')

        result = application_user_export.humanize_data_export_create_changes
        expect(result).to eq(['Base Export Change', 'All Users', 'View Name Change'])
      end
    end
  end
