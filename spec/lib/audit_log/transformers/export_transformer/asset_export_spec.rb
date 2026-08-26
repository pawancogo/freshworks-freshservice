# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ExportTransformer::AssetExport do
    let(:entry) do
      {
       content: {
        type: :asset_export,
        changes: {
         columns: [
          { name: 'name', is_default: true },
          { name: 'workspace_id', is_default: true },
          { name: 'domain', is_default: true, type_field: true },
          { label: 'Custom Column', is_default: false }
         ],
         filter_view: { name: 'View 1', is_additional_filter_applied: true },
         asset_type: { name: 'Hardware', is_child_type_included: true},
         format: 'xlsx'
        }
       }
      }
    end
    let(:options) { {} }
    let(:asset_export) { described_class.new(entry, options) }
    let(:headers) { [{ value: 'name', label: 'Name' }] }

    before do
      allow(Asset::FieldsWrapper).to receive(:export_root_field_headers).and_return(headers)
      allow(CustomTranslate).to receive(:label).with('Custom Column').and_return('Custom Column (Translated)')
    end

    describe '#name_to_translations_map' do
      it 'returns a map of headers to their translations' do
        result = asset_export.name_to_translations_map(headers)
        expect(result).to eq({ 'name' => 'Name' })
      end
    end

    describe '#source' do
      it 'returns "ci"' do
        expect(asset_export.source).to eq('ci')
      end
    end

    describe '#object_name' do
      it 'returns the translated object name' do
        expect(asset_export.object_name({})).to eq('Asset Export')
      end
    end

    describe '#humanized_export_format' do
      it 'returns the correct export format translation' do
        expect(asset_export.humanized_export_format).to eq(["<strong>Exported format:</strong> Excel"])
      end

      it 'returns nil when export format is unavailable' do
        entry[:content][:changes][:format] = 'xls'
        expect(asset_export.humanized_export_format).to eq(["<strong>Exported format:</strong> Excel"])
      end
    end

    describe '#translated_column_labels' do
      it 'returns translated column labels' do
        result = asset_export.translated_column_labels
        expect(result).to eq(['Name', 'workspace_name', 'Domain', 'Custom Column (Translated)'])
      end
    end

    describe '#humanized_view_name_changes' do
      it 'returns the default view name as All Assets' do
        entry[:content][:changes][:filter_view] = {view_id: 'all_assets', is_additional_filter_applied: false}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> All Assets'])
      end

      it 'returns the default view name as All Cloud Assets' do
        entry[:content][:changes][:filter_view] = {view_id: 'all_cloud_assets', is_additional_filter_applied: false}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> All Cloud Assets'])
      end

      it 'returns the default view name as Assets added in last 30 days' do
        entry[:content][:changes][:filter_view] = {view_id: 'assets_added_in_last_30_days', is_additional_filter_applied: false}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> Assets Added in Last 30 Days'])
      end

      it 'returns the default view name as Assets with Warranty Expiring in next 30 Days' do
        entry[:content][:changes][:filter_view] = {view_id: 'assets_with_warranty_expiring_in_next_30_days', is_additional_filter_applied: false}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> Assets with Warranty Expiring in next 30 Days'])
      end

      it 'returns the default view name as All Hardware Assets in Use' do
        entry[:content][:changes][:filter_view] = {view_id: 'assets_in_use', is_additional_filter_applied: false}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> All Hardware Assets in Use'])
      end

      it 'returns the default view name as All cloud assets added in last 30 days' do
        entry[:content][:changes][:filter_view] = {view_id: 'cloud_assets_added_in_last_30_days', is_additional_filter_applied: false}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> Cloud Assets added in last 30 days'])
      end

      it 'returns the default view name as All Assets' do
        entry[:content][:changes][:filter_view] = {view_id: 'all_assets', is_additional_filter_applied: true}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> All Assets with additional filters'])
      end

      it 'returns the default view name as All Cloud Assets' do
        entry[:content][:changes][:filter_view] = {view_id: 'all_cloud_assets', is_additional_filter_applied: true}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> All Cloud Assets with additional filters'])
      end

      it 'returns the default view name as Assets added in last 30 days' do
        entry[:content][:changes][:filter_view] = {view_id: 'assets_added_in_last_30_days', is_additional_filter_applied: true}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> Assets Added in Last 30 Days with additional filters'])
      end

      it 'returns the default view name as Assets with Warranty Expiring in next 30 Days' do
        entry[:content][:changes][:filter_view] = {view_id: 'assets_with_warranty_expiring_in_next_30_days', is_additional_filter_applied: true}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> Assets with Warranty Expiring in next 30 Days with additional filters'])
      end

      it 'returns the default view name as All Hardware Assets in Use' do
        entry[:content][:changes][:filter_view] = {view_id: 'assets_in_use', is_additional_filter_applied: true}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> All Hardware Assets in Use with additional filters'])
      end

      it 'returns the default view name as All cloud assets added in last 30 days' do
        entry[:content][:changes][:filter_view] = {view_id: 'cloud_assets_added_in_last_30_days', is_additional_filter_applied: true}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> Cloud Assets added in last 30 days with additional filters'])
      end

      it 'returns name without translation when filter view id is not present' do
        entry[:content][:changes][:filter_view] = {view_name: 'Test Name'}
        result = asset_export.humanized_view_name_changes
        expect(result).to eq(['<strong>View name:</strong> Test Name'])
      end
    end

    describe '#humanize_data_export_create_changes' do
      it 'aggregates the humanized changes from the base class and adds view and filter changes' do
        entry[:content][:changes][:asset_type] = false
        allow_any_instance_of(AuditLog::Transformers::ExportTransformer::BaseExport)
         .to receive(:humanize_data_export_create_changes)
              .and_return(['Base Export Change'])
        allow(asset_export).to receive(:humanized_view_name_changes).and_return('View Name Change')

        result = asset_export.humanize_data_export_create_changes
        expect(result).to eq(['Base Export Change', 'View Name Change'])
      end

      it 'aggregates the humanized changes from the base class and adds view and filter changes' do
        allow_any_instance_of(AuditLog::Transformers::ExportTransformer::BaseExport)
         .to receive(:humanize_data_export_create_changes)
              .and_return(['Base Export Change'])
        allow(asset_export).to receive(:humanized_filter_changes).and_return('Filter Change')

        result = asset_export.humanize_data_export_create_changes
        expect(result).to eq(['Base Export Change', 'Filter Change'])
      end
    end

    describe '#humanized_filter_changes' do
      it 'returns All Assets when no type is selected' do
        entry[:content][:changes][:asset_type] = {name: 'all_assets'}
        result = asset_export.humanized_filter_changes
        expect(result).to eq(['<strong>Asset type:</strong> All Assets'])
      end

      it 'returns All Assets when no type is selected' do
        entry[:content][:changes][:asset_type] = {name: 'all_cloud_assets'}
        result = asset_export.humanized_filter_changes
        expect(result).to eq(['<strong>Asset type:</strong> All Cloud Assets'])
      end

      it 'return custom name other types were selected' do
        entry[:content][:changes][:asset_type] = {name: 'Hardware', is_child_type_included: false}
        result = asset_export.humanized_filter_changes
        expect(result).to eq(['<strong>Asset type:</strong> Hardware'])
      end

      it 'returns custom name when other types selected with child types' do
        result = asset_export.humanized_filter_changes
        expect(result).to eq(['<strong>Asset type:</strong> Hardware with child asset types included'])
      end
    end
  end
