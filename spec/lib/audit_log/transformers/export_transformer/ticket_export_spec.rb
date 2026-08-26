# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ExportTransformer::TicketExport do
  let(:entry) do
    {
     content: {
      type: :ticket_export,
      changes: {
       columns: [
        { name: 'status', is_default: true },
        { label: 'Custom Column', is_default: false }
       ],
       filter_view: { name: 'View 1', is_additional_filters_applied: true },
       filters: [
        { type: TicketConstants::FILTER_TYPE.TIME_FILTER, name: 'created_at', absolute_time_filter: { start_date: '2023-01-01', end_date: '2023-01-31' } }
       ]
      }
     }
    }
  end
  let(:options) { {} }
  let(:ticket_export) { described_class.new(entry, options) }
  let(:headers) { [{ value: 'status', label: 'Status' }] }

  before do
    allow(Ticket::TicketModelExtension).to receive(:csv_headers).and_return(headers)
    allow(CustomTranslate).to receive(:label).with('Custom Column').and_return('Custom Column (Translated)')
  end

  describe '#name_to_translations_map' do
    it 'returns a map of headers to their translations' do
      result = ticket_export.name_to_translations_map(headers)
      expect(result).to eq({ 'status' => 'Status' })
    end
  end

  describe '#source' do
    it 'returns "ticket"' do
      expect(ticket_export.source).to eq('ticket')
    end
  end

  describe '#object_name' do
    it 'returns the translated object name' do
      allow(I18n).to receive(:t).with('ticket.ticket_export').and_return('Ticket Export')
      expect(ticket_export.object_name({})).to eq('Ticket Export')
    end
  end

  describe '#translated_column_labels' do
    it 'returns translated column labels' do
      result = ticket_export.translated_column_labels
      expect(result).to eq(['Status', 'Custom Column (Translated)'])
    end

    it 'returns translated column labels with unexpected default columns' do
      entry[:content][:changes][:columns] << { name: 'test default column', is_default: true }
      result = ticket_export.translated_column_labels
      expect(result).to eq(['Status', 'Custom Column (Translated)'])
    end
  end

  describe '#humanized_view_name_changes' do
    it 'returns the humanized view name with additional filters' do
      allow(I18n).to receive(:t).with('audit_log.data_export.description.view_name').and_return('View Name')
      allow(I18n).to receive(:t).with('audit_log.data_export.description.with_additional_filters').and_return('with additional filters')
      result = ticket_export.humanized_view_name_changes
      expect(result).to eq(['<strong>View Name:</strong> View 1 with additional filters'])
    end

    it 'returns the humanized view name without additional filters' do
      entry[:content][:changes][:filter_view][:is_additional_filters_applied] = false
      allow(I18n).to receive(:t).with('audit_log.data_export.description.view_name').and_return('View Name')
      allow(I18n).to receive(:t).with('audit_log.data_export.description.with_additional_filters').and_return('with additional filters')
      result = ticket_export.humanized_view_name_changes
      expect(result).to eq(['<strong>View Name:</strong> View 1'])
    end

  end

  describe '#humanized_filter_changes' do
    it 'returns humanized filter changes for time filters' do
      allow(I18n).to receive(:t).with('audit_log.data_export.description.filter_tickets_by').and_return('Filter Tickets By')
      allow(I18n).to receive(:t).with('export_data.created_time').and_return('Created at')
      allow(ticket_export).to receive(:get_absolute_time_filter).and_return('Created at: January 1, 2023 - January 31, 2023')

      result = ticket_export.humanized_filter_changes
      expect(result).to eq(['<strong>Filter Tickets By:</strong> Created at: January 1, 2023 - January 31, 2023'])
    end

    it 'returns humanized filter changes for empty filters' do
      entry =
       {
        content: {
         type: :ticket_export,
         changes: {
          columns: [
           { name: 'status', is_default: true },
           { label: 'Custom Column', is_default: false }
          ],
          filter_view: { name: 'View 1', is_additional_filters_applied: true }
         }
        }
       }
      ticket_export = described_class.new(entry, options)

      allow(I18n).to receive(:t).with('audit_log.data_export.description.filter_tickets_by').and_return('Filter Tickets By')
      allow(I18n).to receive(:t).with('export_data.created_time').and_return('Created at')
      allow(ticket_export).to receive(:get_absolute_time_filter).and_return('Created at: January 1, 2023 - January 31, 2023')

      result = ticket_export.humanized_filter_changes
      expect(result).to eq(nil)
    end

    it 'returns humanized filter changes for non time filter' do
      entry =
       {
        content: {
         type: :ticket_export,
         changes: {
          columns: [
           { name: 'status', is_default: true },
           { label: 'Custom Column', is_default: false }
          ],
          filter_view: { name: 'View 1', is_additional_filters_applied: true },
          filters: [
           { type: nil, name: 'created_at', absolute_time_filter: { start_date: '2023-01-01', end_date: '2023-01-31' } }
          ]
         }
        }
       }
      ticket_export = described_class.new(entry, options)

      allow(I18n).to receive(:t).with('audit_log.data_export.description.filter_tickets_by').and_return('Filter Tickets By')
      allow(I18n).to receive(:t).with('export_data.created_time').and_return('Created at')
      allow(ticket_export).to receive(:get_absolute_time_filter).and_return('Created at: January 1, 2023 - January 31, 2023')

      result = ticket_export.humanized_filter_changes
      expect(result).to eq(nil)
    end

    it 'returns humanized filter changes for empty absolute time filter' do
      entry =
       {
        content: {
         type: :ticket_export,
         changes: {
          columns: [
           { name: 'status', is_default: true },
           { label: 'Custom Column', is_default: false }
          ],
          filter_view: { name: 'View 1', is_additional_filters_applied: true },
          filters: [
           { type: TicketConstants::FILTER_TYPE.TIME_FILTER, name: 'created_at', absolute_time_filter: nil }
          ]
         }
        }
       }
      ticket_export = described_class.new(entry, options)

      allow(I18n).to receive(:t).with('audit_log.data_export.description.filter_tickets_by').and_return('Filter Tickets By')
      allow(I18n).to receive(:t).with('export_data.created_time').and_return('Created at')
      allow(ticket_export).to receive(:get_absolute_time_filter).and_return('Created at: January 1, 2023 - January 31, 2023')

      result = ticket_export.humanized_filter_changes
      expect(result).to eq(nil)
    end

    it 'returns humanized filter changes for relative time filter' do
      entry =
       {
        content: {
         type: :ticket_export,
         changes: {
          columns: [
           { name: 'status', is_default: true },
           { label: 'Custom Column', is_default: false }
          ],
          filter_view: { name: 'View 1', is_additional_filters_applied: true },
          filters: [
           { type: TicketConstants::FILTER_TYPE.TIME_FILTER, name: 'created_at', relative_time_filter: 'last_30_days' }
          ]
         }
        }
       }
      ticket_export = described_class.new(entry, options)

      allow(I18n).to receive(:t).with('audit_log.data_export.description.filter_tickets_by').and_return('Filter Tickets By')
      allow(I18n).to receive(:t).with('export_data.created_time').and_return('Created at')
      allow(I18n).to receive(:t).with('export_data.last_30_days').and_return('Last 30 days')
      allow(I18n).to receive(:t).with('audit_log.data_export.description.filters.relative_filter', **{filter_label: "Created at", filter_value: "Last 30 days"}).and_return('Created at: Last 30 days')
      allow(ticket_export).to receive(:get_relative_filter).and_return('Created at: Last 30 days')

      result = ticket_export.humanized_filter_changes
      expect(result).to eq(['<strong>Filter Tickets By:</strong> Created at: Last 30 days'])
    end

  end

  describe '#get_absolute_time_filter' do
    it 'returns the formatted absolute time filter' do
      allow(ticket_export).to receive(:formated_date).with(Date.parse('2023-01-01'), anything).and_return('January 1, 2023')
      allow(ticket_export).to receive(:formated_date).with(Date.parse('2023-01-31'), anything).and_return('January 31, 2023')
      allow(I18n).to receive(:t).with('audit_log.data_export.description.filters.absolute_filter', hash_including(:start_date, :end_date)).and_return('Created at: January 1, 2023 - January 31, 2023')

      result = ticket_export.get_absolute_time_filter({ start_date: '2023-01-01', end_date: '2023-01-31' }, 'Created at')
      expect(result).to eq('Created at: January 1, 2023 - January 31, 2023')
    end
  end

  describe '#get_relative_time_filter' do
    it 'returns the formatted relative time filter' do
      allow(I18n).to receive(:t).with('export_data.created_at').and_return('Created Time')
      allow(I18n).to receive(:t).with('export_data.relative_filter').and_return('Last 30 days')
      allow(I18n)
       .to receive(:t)
            .with(
             'audit_log.data_export.description.filters.relative_filter',
             **{filter_label: "created_at", filter_value: "Last 30 days"}
            )
            .and_return('Created Time is Last 30 days')

      result = ticket_export.get_relative_time_filter('relative_filter', 'created_at')
      expect(result).to eq('Created Time is Last 30 days')
    end
  end

  describe '#get_filter_label' do
    it 'returns the correct filter label for created_at' do
      allow(I18n).to receive(:t).with('export_data.created_time').and_return('Created Time')
      expect(ticket_export.get_filter_label('created_at')).to eq('Created Time')
    end

    it 'returns the correct filter label for other filters' do
      allow(I18n).to receive(:t).with('export_data.some_filter').and_return('Some Filter')
      expect(ticket_export.get_filter_label('some_filter')).to eq('Some Filter')
    end
  end

  describe '#humanize_data_export_create_changes' do
    it 'aggregates the humanized changes from the base class and adds view and filter changes' do
      allow_any_instance_of(AuditLog::Transformers::ExportTransformer::BaseExport)
       .to receive(:humanize_data_export_create_changes)
            .and_return(['Base Export Change'])
      allow(ticket_export).to receive(:humanized_view_name_changes).and_return('View Name Change')
      allow(ticket_export).to receive(:humanized_filter_changes).and_return('Filter Change')

      result = ticket_export.humanize_data_export_create_changes
      expect(result).to eq(['Base Export Change', 'Filter Change', 'View Name Change'])
    end
  end

  describe 'translate' do
    it 'should translate' do
      allow(I18n).to receive(:t).with('audit_log.jolt_common.description.test', **{}).and_return('Test translation')
      expect(ticket_export.translate('test', {})).to eq('Test translation')
    end
  end

end
