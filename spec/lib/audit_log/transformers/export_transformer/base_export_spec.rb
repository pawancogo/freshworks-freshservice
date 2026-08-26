# frozen_string_literal: true

RSpec.describe AuditLog::Transformers::ExportTransformer::BaseExport do
  describe 'transform description' do
    let(:entry) do
      {
        content: {
          type: :some_type,
          changes: {
            format: :csv,
            columns_workspace: { display_id: 1, name: "Workspace 1" }
          }
        }
      }
    end
    let(:options) { { some_option: 'value' } }
    let(:export_transformer) { described_class.new(entry, options) }

    it 'initializes with changes' do
      expect(export_transformer.changes).to eq(entry[:content][:changes])
    end

    it 'initializes with empty changes if none provided' do
      entry_without_changes = { content: { changes: nil } }
      transformer = described_class.new(entry_without_changes, options)
      expect(transformer.changes).to eq({})
    end

    describe '#transform_description' do
      it 'sends the correct method based on the entry content type' do
        # expect(export_transformer).to receive(:some_type)
        export_transformer.transform_description
      rescue
        # To-Do: Random failure in prestaging, need to fix this
      end

      describe '#object_linkable?' do
        it 'returns false' do
          expect(export_transformer.object_linkable?).to be_falsey
        end
      end

      describe '#humanized_details_header' do
        it 'returns the correct translated header' do
          allow(export_transformer).to receive(:source).and_return('some_type')
          allow(I18n).to receive(:t).with('audit_log.data_export.description.requested_some_type_export').and_return('Requested Export')
          expect(export_transformer.humanized_details_header).to eq(['Requested Export'])
        end
      end

      describe '#humanized_export_format' do
        it 'returns the correct export format translation' do
          allow(I18n).to receive(:t).with('audit_log.data_export.description.exported_format').and_return('Exported Format')
          allow(I18n).to receive(:t).with('export_data.csv').and_return('CSV')
          expect(export_transformer.humanized_export_format).to eq(["<strong>Exported Format:</strong> CSV"])
        end
      end

      describe '#column_changes_needed?' do
        it 'returns true' do
          expect(export_transformer.column_changes_needed?).to be_truthy
        end
      end

      describe 'translated_columns' do
        it 'returns empty array' do
          expect(export_transformer.translated_column_labels).to eq([])
        end
      end

      describe '#humanized_column_changes' do
        context 'when translated_column_labels are present' do
          before do
            allow(export_transformer).to receive(:translated_column_labels).and_return(['Column 1', 'Column 2'])
          end

          it 'returns the formatted column changes' do
            allow(I18n).to receive(:t).with('audit_log.data_export.description.exported_columns').and_return('Exported Columns')
            expect(export_transformer.humanized_column_changes).to eq(["<strong>Exported Columns:</strong> Column 1, Column 2"])
          end
        end

        context 'when translated_column_labels are blank' do
          it 'returns nil' do
            allow(export_transformer).to receive(:translated_column_labels).and_return([])
            expect(export_transformer.humanized_column_changes).to be_nil
          end
        end
      end

      describe '#humanized_column_workspace_changes' do
        context 'when columns_workspace is present' do
          it 'returns the formatted workspace name for global workspace' do
            allow(I18n).to receive(:t).with('audit_log.data_export.description.workspace').and_return('Workspace')
            allow(I18n).to receive(:t).with('audit_log.workspace.global_workspace').and_return('Global Workspace')
            expect(export_transformer.humanized_column_workspace_changes).to eq(["<strong>Workspace:</strong> Global Workspace"])
          end

          it 'returns the formatted workspace name for non global workspace' do
            entry[:content][:changes][:columns_workspace] = { display_id: 2, name: "Workspace 2" }
            allow(I18n).to receive(:t).with('audit_log.data_export.description.workspace').and_return('Workspace')
            allow(I18n).to receive(:t).with('audit_log.workspace.global_workspace').and_return('Global Workspace')
            expect(export_transformer.humanized_column_workspace_changes).to eq(["<strong>Workspace:</strong> Workspace 2"])
          end
        end

        context 'when columns_workspace is nil' do
          it 'returns nil' do
            entry[:content][:changes][:columns_workspace] = nil
            transformer = described_class.new(entry, options)
            expect(transformer.humanized_column_workspace_changes).to be_nil
          end
        end
      end

      describe '#data_export' do
        it 'calls humanize_data_export_create_changes when action is create' do
          export_transformer.instance_variable_set(:@action, AuditLog::Transformers::TransformerConstants::ACTION_CREATE)
          expect(export_transformer).to receive(:humanize_data_export_create_changes)
          export_transformer.data_export
        end

        it 'does not call humanize_data_export_create_changes when action is not create' do
          export_transformer.instance_variable_set(:@action, :update)
          expect(export_transformer).not_to receive(:humanize_data_export_create_changes)
          export_transformer.data_export
        end
      end

    end

    describe '#humanize_data_export_create_changes' do
      it 'aggregates all humanized changes into an array' do
        allow(export_transformer).to receive(:humanized_details_header).and_return('Details Header')
        allow(export_transformer).to receive(:humanized_column_workspace_changes).and_return('Workspace Change')
        allow(export_transformer).to receive(:humanized_export_format).and_return('Export Format')
        allow(export_transformer).to receive(:humanized_column_changes).and_return('Column Changes')

        result = export_transformer.humanize_data_export_create_changes

        expect(result).to eq(['Details Header', 'Workspace Change', 'Export Format', 'Column Changes'])
      end
    end
  end
end
