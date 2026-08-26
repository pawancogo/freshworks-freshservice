# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ::Export::Location, type: :model do
  let(:params) do
    {
      csv_hash: { 'Location Name' => 'name', 'Address' => 'address' },
      data_hash: [{ 'condition' => 'workspace_state', 'value' => 'active' }],
      portal_url: 'https://example.com'
    }
  end
  let(:type) { 'location' }
  let(:location_export) { described_class.new(params, type) }

  describe '#initialize' do
    it 'initializes with the correct parameters' do
      expect(location_export.instance_variable_get(:@csv_hash)).to eq({ 'Address' => 'address' , 'Location Name' => 'name' })
      expect(location_export.instance_variable_get(:@data_hash)).to eq([{ 'condition' => 'workspace_state', 'value' => 'active' }])
      expect(location_export.instance_variable_get(:@type)).to eq('location')
      expect(location_export.instance_variable_get(:@portal_url)).to eq('https://example.com')
    end
  end

  describe '#export_data' do
    before do
      allow(location_export).to receive(:build_csv_string).and_return('csv_content')
      allow(location_export).to receive(:check_and_create_export)
      allow(location_export).to receive(:build_file)
      allow(location_export).to receive(:hash_url)
      allow(DataExportMailer).to receive_message_chain(:location_export, :deliver_custom)
    end

    it 'builds the CSV string and sends the export email' do
      expect(location_export).to receive(:build_csv_string)
      expect(location_export).to receive(:check_and_create_export).with('location')
      expect(location_export).to receive(:build_file).with('csv_content', 'location')
      expect(DataExportMailer).to receive_message_chain(:location_export, :deliver_custom)

      location_export.export_data
    end

    it 'handles exceptions and logs errors' do
      allow(location_export).to receive(:build_csv_string).and_raise(StandardError, 'Test error')
      expect(NewRelic::Agent).to receive(:notice_error)
      begin
        location_export.export_data
      rescue => e
        expect(e)
      end
    end
  end

  describe '#build_csv_string' do
    let(:csv_hash) { { 'Location Name' => 'name', 'Address' => 'address' } }
    let(:record) { double('Record', address: 'Address', name: 'Location Name') }
    let(:fake_relation) { double('ActiveRecord::Relation', find_each: [record]) }

    before do
      location_export.instance_variable_set(:@csv_hash, csv_hash)
      allow(location_export).to receive(:fetch_locations).and_return(fake_relation)
      allow(location_export).to receive(:process_record).and_return(['Test Address', 'Test Location'])
    end

    it 'generates a CSV string' do
      csv_string = location_export.send(:build_csv_string)
      expect(csv_string).to include('Location Name,Address')
    end
  end

  describe '#build_csv_string' do
    let(:csv_hash) { { "name_#{Account.current.id}" => 'name', 'Address' => 'address' } }
    let(:record) { double('Record') }
    let(:relation_double) { double('ActiveRecord::Relation') }

    before do
      location_export.instance_variable_set(:@csv_hash, csv_hash)
      allow(location_export).to receive(:fetch_locations).and_return(relation_double)
      allow(relation_double).to receive(:find_each).and_yield(record)
      allow(location_export).to receive(:process_record).and_return(['Name Value', 'Address Value'])
    end

    it 'generates a CSV string with headers in sorted order and unescaped ones' do
      csv_string = location_export.send(:build_csv_string)
      expect(csv_string).to include('name_1,Address') # assumes Account.current.id == 1
      expect(csv_string).to include('Name Value,Address Value')
    end

    it 'generates a CSV string with headers in sorted order and unescaped ones without address field' do
      location_export.instance_variable_set(:@csv_hash, { "name_#{Account.current.id}" => 'name' })
      csv_string = location_export.send(:build_csv_string)
      expect(csv_string).to include('name_1') # assumes Account.current.id == 1
      expect(csv_string).to include('Name Value')
    end
  end

  describe '#process_record' do
    let(:record) { double('Record') }

    before do
      location_export.instance_variable_set(:@csv_hash, { 'Is Primary' => 'is_primary', 'Created At' => 'created_at' })
      stub_const("Export::Location::DATE_TIME_PARSE", [:created_at])
      allow(record).to receive(:workspace_id).and_return(1)
      allow(record).to receive(:id).and_return(2)
      allow(record).to receive(:read_attribute).with('created_at').and_return('2023-05-01T10:00:00Z')
      allow(location_export).to receive(:primary_location?).with(1, 2).and_return(true)
      allow(location_export).to receive(:export_datetime_format).and_return('2023-05-01T10:00:00Z')
    end

    it 'processes is_primary and date fields properly' do
      result = location_export.send(:process_record, record, %w[is_primary created_at])
      expect(result).to eq(%w[true 2023-05-01T10:00:00Z])
    end
  end

  describe '#export_data' do
    before do
      allow(location_export).to receive(:build_csv_string).and_raise(StandardError, 'error!')
      allow(location_export).to receive(:check_and_create_export)
      location_export.instance_variable_set(:@data_export, double('Export', failure!: true))
      allow(NewRelic::Agent).to receive(:notice_error)
    end

    it 'calls failure! on data_export during error' do
      expect(NewRelic::Agent).to receive(:notice_error).once
      expect(location_export.instance_variable_get(:@data_export)).to receive(:failure!)
      expect { location_export.export_data }.not_to raise_error
    end
  end

  describe '#export_datetime_format' do

    it 'handles headers with and without _account_id suffix' do
      csv_hash = { "name_#{Account.current.id}" => 'name', 'Plain Header' => 'other_field' }
      location_export.instance_variable_set(:@csv_hash, csv_hash)
      allow(location_export).to receive(:fetch_locations).and_return(double(find_each: []))

      expect { location_export.send(:build_csv_string) }.not_to raise_error
    end

    it 'builds query without workspace_state condition' do
      params[:data_hash] = [{ 'condition' => 'workspace_ids', 'value' => '[1,2]' }]
      location_export = described_class.new(params, type)

      allow(Account.current).to receive(:cmdb_locations).and_return(double.as_null_object)
      expect { location_export.send(:fetch_locations) }.not_to raise_error
    end

    it 'handles export_data exception and logs full error with backtrace' do
      location_export.instance_variable_set(:@data_export, double('Export', failure!: true))
      allow(location_export).to receive(:build_csv_string).and_raise(StandardError.new('Boom'))

      expect(NewRelic::Agent).to receive(:notice_error)
      expect(location_export.instance_variable_get(:@data_export)).to receive(:failure!) do |msg|
        expect(msg).to include("Boom")
        expect(msg).to include("export_data") # part of the backtrace
      end

      expect { location_export.export_data }.not_to raise_error
    end
  end

  describe '#process_record' do
    let(:record) do
      double('Record',
             workspace_id: 1,
             id: 10,
             read_attribute: nil
      )
    end

    let(:headers) { %w[is_primary name updated_at empty_field] }

    before do
      # Define which fields are treated as datetime
      stub_const('Export::Location::DATE_TIME_PARSE', [:updated_at])

      # Stub helper methods
      allow(location_export).to receive(:primary_location?).with(1, 10).and_return(true)
      allow(location_export).to receive(:escape_html) { |val| "escaped_#{val}" }
      allow(location_export).to receive(:strip_formula_injection) { |val| "safe_#{val}" }
      allow(location_export).to receive(:export_datetime_format) { |val| "formatted_#{val}" }
    end

    it 'processes is_primary field correctly' do
      result = location_export.send(:process_record, record, ['is_primary'])
      expect(result).to eq(['escaped_safe_true'])
    end

    it 'processes a normal non-date attribute' do
      allow(record).to receive(:read_attribute).with('name').and_return('John Doe')

      result = location_export.send(:process_record, record, ['name'])
      expect(result).to eq(['escaped_safe_John Doe'])
    end

    it 'processes a datetime attribute' do
      allow(record).to receive(:read_attribute).with('updated_at').and_return('2025-05-05 10:00:00')

      result = location_export.send(:process_record, record, ['updated_at'])
      expect(result).to eq(['escaped_safe_2025-05-05 10:00:00'])
    end

    it 'processes a nil attribute (data.present? false)' do
      allow(record).to receive(:read_attribute).with('empty_field').and_return(nil)

      result = location_export.send(:process_record, record, ['empty_field'])
      expect(result).to eq(['escaped_safe_']) # nil.to_s becomes empty string
    end

    it 'processes multiple headers including is_primary, datetime, and normal' do
      allow(record).to receive(:read_attribute).with('name').and_return('Jane')
      allow(record).to receive(:read_attribute).with('updated_at').and_return('2025-05-05 11:00:00')
      allow(record).to receive(:read_attribute).with('empty_field').and_return(nil)

      result = location_export.send(:process_record, record, headers)
      expect(result).to eq([
                             'escaped_safe_true',                   # is_primary
                             'escaped_safe_Jane',                   # name
                             'escaped_safe_2025-05-05 11:00:00', # datetime
                             'escaped_safe_'                        # nil field
                           ])
    end
  end

  describe '#fetch_location test scenarios', account_mode: :msp do

    it 'returns locations without filters or joins when no headers or filters present' do
      csv_hash = { some_field: 'some_value' }
      data_hash = []
      export = described_class.new({ csv_hash: csv_hash, data_hash: data_hash }, 'location')
      result = export.send(:fetch_locations)
      expect(result.to_sql).to include('AND NOT (workspaces.state = \'2\')')
    end

    it 'filters by workspace_ids when present' do
      csv_hash = { some_field: 'some_value' }
      data_hash = [{ 'condition' => 'workspace_ids', 'value' => [10, 20] }]
      export = described_class.new({ csv_hash: csv_hash, data_hash: data_hash }, 'location')
      result = export.send(:fetch_locations)
      expect(result.to_sql).to include('AND (workspaces.display_id IN (\'10\',\'20\'))')
    end

    it 'joins workspace and address and selects extra fields based on headers' do
      csv_hash = { field1: 'workspace_name', field2: 'address' }
      data_hash = [{ 'condition' => 'workspace_state', 'value' => '1' }]

      export = described_class.new({ csv_hash: csv_hash, data_hash: data_hash }, 'location')

      scope = double(:scope)

      allow(Account).to receive(:current).and_return(double(cmdb_locations: scope))
      allow(scope).to receive(:joins).with(:workspace).and_return(scope)
      allow(scope).to receive(:left_joins).with(:address).and_return(scope)
      allow(scope).to receive(:select).and_return(scope)
      allow(scope).to receive(:where).with(workspaces: { state: 1 }).and_return(scope)
      allow(export).to receive(:hash_url).and_return('hashed_url')

      result = export.send(:fetch_locations)

      expect(result).to eq(scope)
    end

    it 'filters by workspace_state and workspace_ids without joins or extra selects' do
      csv_hash = { f1: 'some_field' }
      data_hash = [
        { 'condition' => 'workspace_state', 'value' => '2' },
        { 'condition' => 'workspace_ids', 'value' => [5] }
      ]

      export = described_class.new({ csv_hash: csv_hash, data_hash: data_hash }, 'location')

      scope = double(:scope)

      allow(Account).to receive(:current).and_return(double(cmdb_locations: scope))
      allow(scope).to receive(:select).and_return(scope)
      allow(scope).to receive(:where).with(workspaces: { state: 2 }).and_return(scope)
      allow(scope).to receive(:where).with('workspaces.display_id IN (?)', [5]).and_return(scope)
      allow(scope).to receive(:joins).with(:workspace).and_return(scope)
      allow(export).to receive(:parse_workspace_ids).and_return([5])
      allow(export).to receive(:hash_url).and_return('hashed_url')

      result = export.send(:fetch_locations)

      expect(result).to eq(scope)
    end

    it 'does not append empty csv_data' do
      csv_mock = []
      headers = %w[name address]

      export = described_class.new({}, [])

      dummy_record = double(:record)

      relation_mock = double(find_each: [dummy_record])
      allow(export).to receive(:fetch_locations).and_return(relation_mock)
      allow(export).to receive(:process_record).with(dummy_record, headers).and_return([])
      allow(export).to receive(:hash_url).and_return('hashed_url')

      export.send(:map_csv, csv_mock, headers)

      expect(csv_mock).to be_empty
    end

    it 'initializes with default values when csv_hash is nil' do
      params = {
        csv_hash: nil,
        data_hash: [{ 'condition' => 'workspace_ids', 'value' => ['1'] }],
        portal_url: 'http://example.com'
      }

      export = described_class.new(params, 'location')
      allow(export).to receive(:hash_url).and_return('hashed_url')

      expect(export.instance_variable_get(:@csv_hash)).to eq({})
      expect(export.instance_variable_get(:@data_hash)).to eq(params[:data_hash])
      expect(export.instance_variable_get(:@type)).to eq('location')
      expect(export.instance_variable_get(:@portal_url)).to eq('http://example.com')
    end

    it 'skips CSV generation when csv_hash is empty' do
      params = {
        csv_hash: {},
        data_hash: [],
        portal_url: 'http://example.com'
      }

      export = described_class.new(params, 'location')
      allow(export).to receive(:hash_url).and_return('hashed_url')

      allow(export).to receive(:check_and_create_export)
      allow(export).to receive(:build_file)
      allow(DataExportMailer).to receive_message_chain(:location_export, :deliver_custom)

      expect(export).not_to receive(:build_csv_string)

      export.send(:export_data)
    end

    it 'handles exception and logs error in export_data' do
      params = {
        csv_hash: {},
        data_hash: [],
        portal_url: 'http://example.com'
      }

      export = described_class.new(params, 'location')
      export.instance_variable_set(:@data_export, double(failure!: true)) # 👈 move this out of `allow`
      allow(export).to receive(:hash_url).and_return('hashed_url')

      dummy_error = StandardError.new('Something went wrong')
      dummy_error.set_backtrace(['line 1', 'line 2'])

      allow(export).to receive(:check_and_create_export).and_raise(dummy_error)
      allow(NewRelic::Agent).to receive(:notice_error)

      expect(NewRelic::Agent).to receive(:notice_error).with(dummy_error)

      export.send(:export_data)
    end

    it 'skips appending when csv_data is empty' do
      export = described_class.new({}, [])
      csv_mock = []

      dummy_record = double(:record)
      headers = %w[name address]

      allow(export).to receive(:fetch_locations).and_return(double(find_each: [dummy_record]))
      allow(export).to receive(:process_record).with(dummy_record, headers).and_return([])

      export.send(:map_csv, csv_mock, headers)

      expect(csv_mock).to be_empty
    end

    it 'skips appending csv_data when process_record returns empty array' do
      export = described_class.new({}, [])
      csv_mock = []

      dummy_record = double(:record)
      headers = %w[name address]

      # Simulate ActiveRecord::Relation.find_each behavior
      scope = double(:scope)
      allow(scope).to receive(:find_each).and_yield(dummy_record)
      allow(export).to receive(:fetch_locations).and_return(scope)

      allow(export).to receive(:process_record).with(dummy_record, headers).and_return([]) # triggers `.any? == false`

      export.send(:map_csv, csv_mock, headers)

      expect(csv_mock).to be_empty
    end
  end

  describe '#primary_location?' do
    let(:client_id) { 42 }
    let(:location_id) { 99 }
    let(:account) { double('Account') }
    let(:workspaces_from_cache) { double('WorkspacesFromCache') }
    let(:workspace) { double('Workspace') }
    let(:workspace_strategy) { double('WorkspaceStrategy') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:workspaces_from_cache).and_return(workspaces_from_cache)
    end

    it 'returns true when workspace is found and location_id matches' do
      allow(workspaces_from_cache).to receive(:find_by).with(display_id: client_id).and_return(workspace)
      allow(workspace).to receive(:workspace_strategy).and_return(workspace_strategy)
      allow(workspace_strategy).to receive(:meta_data).and_return({ 'location_id' => location_id.to_s })
      expect(location_export.send(:primary_location?, client_id, location_id)).to be true
    end

    it 'returns false when workspace is found and location_id does not match' do
      allow(workspaces_from_cache).to receive(:find_by).with(display_id: client_id).and_return(workspace)
      allow(workspace).to receive(:workspace_strategy).and_return(workspace_strategy)
      allow(workspace_strategy).to receive(:meta_data).and_return({ 'location_id' => '123' })
      expect(location_export.send(:primary_location?, client_id, location_id)).to be false
    end

    it 'returns false when workspace is found but workspace_strategy is nil' do
      allow(workspaces_from_cache).to receive(:find_by).with(display_id: client_id).and_return(workspace)
      allow(workspace).to receive(:workspace_strategy).and_return(nil)
      expect(location_export.send(:primary_location?, client_id, location_id)).to be false
    end

    it 'returns false when workspace_strategy meta_data is nil' do
      allow(workspaces_from_cache).to receive(:find_by).with(display_id: client_id).and_return(workspace)
      allow(workspace).to receive(:workspace_strategy).and_return(workspace_strategy)
      allow(workspace_strategy).to receive(:meta_data).and_return(nil)
      expect(location_export.send(:primary_location?, client_id, location_id)).to be false
    end

    it 'returns false when workspace_strategy meta_data does not have location_id' do
      allow(workspaces_from_cache).to receive(:find_by).with(display_id: client_id).and_return(workspace)
      allow(workspace).to receive(:workspace_strategy).and_return(workspace_strategy)
      allow(workspace_strategy).to receive(:meta_data).and_return({})
      expect(location_export.send(:primary_location?, client_id, location_id)).to be false
    end

    it 'returns false when workspace is not found' do
      allow(workspaces_from_cache).to receive(:find_by).with(display_id: client_id).and_return(nil)
      expect(location_export.send(:primary_location?, client_id, location_id)).to be false
    end
  end
end
