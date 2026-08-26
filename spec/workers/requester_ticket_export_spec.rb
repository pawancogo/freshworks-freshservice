# frozen_string_literal: true

require 'spec_helper'

describe Helpdesk::RequesterTicketsExportWorker do
  include TicketHelper
  include UsersHelper

  before_all do
    @account.make_current
    @agent.make_current
  end

  def tickets(count)
    tickets = []
    count.times do
      tickets << create_ticket
    end
    tickets
  end

  it 'should export tickets that are shared with a requester' do
    shared_tickets = tickets(3)
    test_user = add_new_user(@account)
    shared_tickets.each do |tkt|
      tkt.sharer_subscriptions.create( user_id: test_user.id)
    end
    test_user.make_current
    export_params = export_requester_params_constructor
    export_params[:conditions] = { 'filter' => 'ticket_shared_with_me'}
    obj = Helpdesk::RequesterTicketsExportWorker.new(export_params)
    exported_ticket = obj.safe_send(:ticket_data, export_params[:export_fields].keys.sort)
    assert_equal shared_tickets.map(&:display_id), exported_ticket.map { |ticket| ticket[0] }
  ensure
    @agent.make_current
  end

  it 'should export all tickets that are created by requester' do
    all_tickets = tickets(5)
    test_user = add_new_user(@account)
    all_tickets.each_with_index do |tkt, _index|
      tkt.requester = test_user
      tkt.save!
    end
    test_user.make_current
    export_params = export_requester_params_constructor
    export_params[:conditions] = { 'filter' => 'all'}
    obj = Helpdesk::RequesterTicketsExportWorker.new(export_params)
    exported_ticket = obj.safe_send(:ticket_data, export_params[:export_fields].keys.sort)
    assert_equal all_tickets.map(&:display_id), exported_ticket.map { |ticket| ticket[0] }
  end

  describe 'FileMerger' do
    describe '#merge_file_string' do
      let(:csv_data) { [%w[Header1,Header2 row1col1,row1col2], %w[Header1,Header2 row2col1,row2col2]] }
      let(:xlsx_package) do
        Axlsx::Package.new.tap do |pkg|
          sheet = pkg.workbook.add_worksheet(name: 'Sheet1')
          sheet.add_row %w[Header1 Header2]
          sheet.add_row %w[row1col1 row1col2]
        end
      end
      let(:file_string) { [file1: xlsx_package, file2: xlsx_package] }

      context 'when file_string is not an array' do
        it 'returns the original file_string' do
          requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)
          result = requester_tickets_export_worker_instance.send(:merge_file_string, 'not_an_array')
          expect(result).to eq('not_an_array')
        end
      end

      context 'when format is "csv"' do
        it 'calls merge_csv and returns the merged CSV string' do
          requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)
          result = requester_tickets_export_worker_instance.send(:merge_file_string, csv_data, 'csv')
          expect(result).to eq('row1col1,row1col2')
        end
      end

      context 'when format is "xlsx"' do
        it 'calls merge_xlsx and returns the merged XLSX package' do
          requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new
          allow_any_instance_of(Helpdesk::RequesterTicketsExportWorker).to receive(:merge_xlsx).and_return('merged_xlsx_package')
          result = requester_tickets_export_worker_instance.send(:merge_file_string, file_string, 'xlsx')
          expect(result).to eq('merged_xlsx_package')
        end
      end

      context 'when format is neither "csv" nor "xlsx"' do
        it 'defaults to merging as CSV' do
          requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)
          result = requester_tickets_export_worker_instance.send(:merge_file_string, csv_data)
          expect(result).to eq('row1col1,row1col2')
        end
      end
    end
  end

  describe '#merge_csv' do
    it 'merges multiple CSV strings, keeping the header only once' do
      file_string = {
        file1: "Header1,Header2,Header3\nrow1col1,row1col2,row1col3\nrow2col1,row2col2,row2col3",
        file2: "Header1,Header2,Header3\nrow3col1,row3col2,row3col3\nrow4col1,row4col2,row4col3"
      }
      requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)
      expected_result = "Header1,Header2,Header3\nrow1col1,row1col2,row1col3\nrow2col1,row2col2,row2col3\nrow3col1,row3col2,row3col3\nrow4col1,row4col2,row4col3"

      expect(requester_tickets_export_worker_instance.send(:merge_csv, file_string)).to eq(expected_result)
    end

    it 'handles a single CSV string without removing the header' do
      file_string = {
        file1: "Header1,Header2,Header3\nrow1col1,row1col2,row1col3\nrow2col1,row2col2,row2col3"
      }
      requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)
      expected_result = "Header1,Header2,Header3\nrow1col1,row1col2,row1col3\nrow2col1,row2col2,row2col3"

      expect(requester_tickets_export_worker_instance.send(:merge_csv, file_string)).to eq(expected_result)
    end

    it 'returns an empty string if the input is empty' do
      file_string = {}
      requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)

      expect(requester_tickets_export_worker_instance.send(:merge_csv, file_string)).to eq('')
    end

    it 'handles CSV strings with different headers' do
      file_string = {
        file1: "Header1,Header2,Header3\nrow1col1,row1col2,row1col3",
        file2: "DifferentHeader1,DifferentHeader2,DifferentHeader3\nrow2col1,row2col2,row2col3"
      }
      requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)

      expected_result = "Header1,Header2,Header3\nrow1col1,row1col2,row1col3\nrow2col1,row2col2,row2col3"

      expect(requester_tickets_export_worker_instance.send(:merge_csv, file_string)).to eq(expected_result)
    end

    it 'handles CSV strings with no data rows' do
      file_string = {
        file1: "Header1,Header2,Header3\n",
        file2: "Header1,Header2,Header3\n"
      }
      requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)

      expected_result = 'Header1,Header2,Header3'

      expect(requester_tickets_export_worker_instance.send(:merge_csv, file_string)).to eq(expected_result)
    end
  end

  describe 'Xlsx Merger' do
    let(:package1) do
      Axlsx::Package.new.tap do |pkg|
        sheet = pkg.workbook.add_worksheet(name: 'Sheet1')
        sheet.add_row %w[Header1 Header2 Header3]
        sheet.add_row %w[row1col1 row1col2 row1col3]
      end
    end

    let(:package2) do
      Axlsx::Package.new.tap do |pkg|
        sheet = pkg.workbook.add_worksheet(name: 'Sheet1')
        sheet.add_row %w[Header1 Header2 Header3]
        sheet.add_row %w[row2col1 row2col2 row2col3]
      end
    end

    describe '#merge_xlsx' do
      it 'merges multiple XLSX packages into a single sheet, including headers only once' do
        packages = { file1: package1, file2: package2 }
        requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)
        result_package = requester_tickets_export_worker_instance.send(:merge_xlsx, packages)
        merged_sheet = result_package.workbook.worksheets.first

        expected_rows = [
          %w[Header1 Header2 Header3],
          %w[row1col1 row1col2 row1col3],
          %w[row2col1 row2col2 row2col3]
        ]

        actual_rows = merged_sheet.rows.map { |row| row.cells.map(&:value) }
        expect(actual_rows).to eq(expected_rows)
      end
    end

    describe '#add_rows_to_sheet' do
      let(:merged_worksheet) { Axlsx::Package.new.workbook.add_worksheet(name: 'merged_sheet') }

      context 'when header is included' do
        it 'adds rows excluding the header' do
          requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)
          requester_tickets_export_worker_instance.send(:add_rows_to_sheet, merged_worksheet, package1, true)
          requester_tickets_export_worker_instance.send(:add_rows_to_sheet, merged_worksheet, package2, true)

          expected_rows = [
            %w[row1col1 row1col2 row1col3],
            %w[row2col1 row2col2 row2col3]
          ]

          actual_rows = merged_worksheet.rows.map { |row| row.cells.map(&:value) }
          expect(actual_rows).to eq(expected_rows)
        end
      end

      context 'when header is not included' do
        it 'adds all rows including the header' do
          requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)
          requester_tickets_export_worker_instance.send(:add_rows_to_sheet, merged_worksheet, package1, false)
          requester_tickets_export_worker_instance.send(:add_rows_to_sheet, merged_worksheet, package2, false)

          expected_rows = [
            %w[Header1 Header2 Header3],
            %w[row1col1 row1col2 row1col3],
            %w[Header1 Header2 Header3],
            %w[row2col1 row2col2 row2col3]
          ]

          actual_rows = merged_worksheet.rows.map { |row| row.cells.map(&:value) }
          expect(actual_rows).to eq(expected_rows)
        end
      end
    end
  end

  describe '#safe_field_value' do
    let(:item) { double('Item') }

    context 'when item.field_value does not raise an exception' do
      it 'returns the field value as a string' do
        allow(item).to receive(:field_value).with('test_value', :value_as_str).and_return('test_result')

        requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)
        result = requester_tickets_export_worker_instance.send(:safe_field_value, item, 'test_value')

        expect(result).to eq('test_result')
      end
    end

    context 'when item.field_value raises an exception' do
      it 'returns an empty string' do
        allow(item).to receive(:field_value).with('test_value', :value_as_str).and_raise(StandardError)

        requester_tickets_export_worker_instance = Helpdesk::RequesterTicketsExportWorker.new(export_requester_params_constructor)
        result = requester_tickets_export_worker_instance.send(:safe_field_value, item, 'test_value')

        expect(result).to eq('')
      end
    end
  end

  def export_requester_params_constructor
    export_params = { start_date: '30'.to_i.days.ago.beginning_of_day.to_s, end_date: Time.zone.now.end_of_day.to_s, ticket_state_filter: 'created_at',
    export_fields: { display_id: 'Ticket Id', subject: 'Subject', status_name: 'Status', requester_info: 'Requester Email'}, format: 'csv', conditions: { department_id: '0', filter: 'all'}
    }
    export_params
  end
end
