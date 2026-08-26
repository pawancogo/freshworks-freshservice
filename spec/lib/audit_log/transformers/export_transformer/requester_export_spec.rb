# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ExportTransformer::RequesterExport do
  let(:entry) do
    {
     content: {
      type: :data_export,
      changes: {
       columns: [
        { is_default: true, label: "First Name", name: "first_name" },
        { is_default: false, label: "Custom Field", name: "cf_custom_field" }
       ],
       filters: [
        { all_contacts: false }
       ],
       format: 'csv'
      }
     }
    }
  end

  let(:options) { {} }
  let(:requester_export_transformer) { described_class.new(entry, options) }

  describe '#translated_column_labels' do
    it 'returns column labels' do
      allow(User).to receive(:current).and_return(get_admin)
      result = requester_export_transformer.translated_column_labels
      expect(result).to eq(["First Name", "Custom Field"])
    end
  end

  describe '#source' do
    it 'return source of transformer class as agent' do
      result = requester_export_transformer.source
      expect(result).to eq('requester')
    end
  end

  describe '#humanized_filter_changes' do
    it 'return filter in humanized format' do
      result = requester_export_transformer.humanized_filter_changes
      expect(result.first).to eq('<strong>Filter requesters by:</strong> Active Requesters')
    end
  end

  describe '#humanized_filter_changes' do
    before do
      @account.make_current
      allow(@account).to receive(:msp_enabled?).and_return(true)
    end
    it 'return filter in humanized format when msp enabled' do
      result = requester_export_transformer.humanized_filter_changes
      expect(result.first).to eq('<strong>Filter contacts by:</strong> Active Contacts')
    end
  end

  describe '#humanized_filter_changes' do
    it 'return filter in humanized format for all request' do
      entry[:content][:changes][:filters] = [{ all_contacts: true }]
      all_requester_export_transformer = described_class.new(entry, options)
      result = all_requester_export_transformer.humanized_filter_changes
      expect(result.first).to eq('<strong>Filter requesters by:</strong> All Requesters')
    end
  end

  describe '#humanized_filter_changes' do
    it 'return nil when filter is blank' do
      entry[:content][:changes][:filters] = []
      all_requester_export_transformer = described_class.new(entry, options)
      result = all_requester_export_transformer.humanized_filter_changes
      expect(result).to eq(nil)
    end
  end

  describe '#humanize_data_export_create_changes' do
    it 'aggregates the humanized changes from the base class and adds view and filter changes' do
      allow(User).to receive(:current).and_return(get_admin)
      result = requester_export_transformer.humanize_data_export_create_changes
      expect(result).to eq([["Requested requester export"], ["<strong>Exported format:</strong> CSV"], ["<strong>Exported columns:</strong> First Name, Custom Field"], ["<strong>Filter requesters by:</strong> Active Requesters"]])
    end
  end
end
