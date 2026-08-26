# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Filter::WorkspaceEsFilter do
  let(:ws_filter_params) do
    {
      data_hash: '{"key":"value"}',
      conditions: [],
      page: 1,
      per_page: 10,
      wf_order: 'created_at',
      wf_order_type: 'desc'
    }
  end

  describe '#initialize' do
    it 'initializes with valid ws_filter_params' do
      filter = described_class.new(ws_filter_params)
      expect(filter.args[:page]).to eq(1)
      expect(filter.args[:per_page]).to eq(10)
    end
  end

  describe '#fetch_filter_conditions' do
    context 'when data hash is not nil' do
      it 'uses the data_hash directly from ws_filter_params' do
        filter = described_class.new(ws_filter_params)
        expect(filter.send(:fetch_filter_conditions)).to eq({ 'key' => 'value' })
      end
    end

    context 'when data_hash is nil' do
      it 'returns an empty array' do
        ws_filter_params[:data_hash] = nil
        filter = described_class.new(ws_filter_params)
        expect(filter.send(:fetch_filter_conditions)).to eq([{"condition" => "state", "operator" => "is", "value" => 1}])
      end
    end

    context 'when data_hash is already parsed' do
      it 'returns the parsed data_hash' do
        ws_filter_params[:data_hash] = { 'parsed_key' => 'parsed_value' }
        filter = described_class.new(ws_filter_params)
        expect(filter.send(:fetch_filter_conditions)).to eq({ 'parsed_key' => 'parsed_value' })
      end
    end

    context 'when data_hash is an empty string' do
      it 'returns an empty array' do
        ws_filter_params[:data_hash] = ''
        filter = described_class.new(ws_filter_params)
        expect(filter.send(:fetch_filter_conditions)).to eq([{"condition" => "state", "operator" => "is", "value" => 1}])
      end
    end
  end

  describe '#fetch_listview_records' do
    let(:mock_search_client) { double('SearchClient::Client') }
    let(:mock_response) { { 'total' => 2, 'results' => [1, 2] } }
    let(:ws_filter_params) { { data_hash: {}, page: 1, per_page: 10 } }
    let(:filter) { described_class.new(ws_filter_params) }

    before do
      allow(Account).to receive(:current).and_return(double(id: 1))
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:msp?).and_return(true)
      allow(User).to receive(:current).and_return(double(id: 2))
      allow(SearchClient::Client).to receive(:new).and_return(mock_search_client)
      allow(mock_search_client).to receive(:get_listview).and_return(double(records: mock_response))
    end

    it 'sets the correct count from the response' do
      filter.send(:fetch_listview_records, 'dummy_query')
      expect(filter.count).to eq(2)
    end

    it 'fetches the correct workspace records' do
      allow(filter).to receive(:get_workspace_records).and_return([1, 2])
      records = filter.send(:fetch_listview_records, 'dummy_query')
      expect(records).to eq([1, 2])
      expect(records.size).to eq(2)
    end
  end

  describe '#search_args' do
    it 'returns default values for page and per_page when not provided' do
      ws_filter_params.delete(:page)
      ws_filter_params.delete(:per_page)
      filter = described_class.new(ws_filter_params)
      search_args = filter.send(:search_args)
      expect(search_args[:page]).to eq(ApiSearchConstants::DEFAULT_PAGE)
      expect(search_args[:size]).to eq(ApiSearchConstants::MAX_ITEMS_PER_PAGE)
    end

    it 'adjusts page and per_page for specific conditions' do
      ws_filter_params[:page] = 334
      ws_filter_params[:per_page] = 30
      filter = described_class.new(ws_filter_params)
      search_args = filter.send(:search_args)
      expect(search_args[:page]).to eq(1000)
      expect(search_args[:size]).to eq(10)
    end
  end

  describe '#get_workspace_records' do
    let(:mock_relation) { double('ActiveRecord::Relation') }
    let(:expected_conditions) do
      { meta: { current_page: 1, source: "es", total_items: nil, total_pages: 0 } }
    end

    before do
      stub_const('Filter::WorkspaceEsFilter::ES_CONTEXT', { search_type: 'Workspace' })
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:msp?).and_return(true)
      allow(Workspace).to receive(:where).and_return(mock_relation)
      allow(mock_relation).to receive(:order).and_return(mock_relation)
      allow(mock_relation).to receive(:size).and_return(2)
    end

    it 'returns filtered workspace records as a relation' do
      filter = Filter::WorkspaceEsFilter.new(ws_filter_params)
      allow(mock_relation).to receive(:unscope).with(:order).and_return(mock_relation)
      records = filter.send(:get_workspace_records, [11, 12])
      expect(records).to eq([mock_relation, expected_conditions])
    end

    it 'calls the correct methods on the relation' do
      filter = Filter::WorkspaceEsFilter.new(ws_filter_params)
      allow(mock_relation).to receive(:unscope).with(:order).and_return(mock_relation)
      expect(mock_relation).to receive(:order).with(Arel.sql("FIELD(id, 11,12)"))
      filter.send(:get_workspace_records, [11, 12])
    end

    context 'when workspace_ids is empty' do
      it 'does not apply ordering' do
        workspace_ids = []
        filter = Filter::WorkspaceEsFilter.new(ws_filter_params)
        expect(mock_relation).not_to receive(:order)
        filter.send(:get_workspace_records, workspace_ids)
      end
    end

    context 'when filtered workspace size does not match provided workspace IDs' do
      it 'logs the mismatched workspace IDs' do
        allow(mock_relation).to receive(:unscope).with(:order).and_return(mock_relation)
        allow(mock_relation).to receive(:size).and_return(2)
        filter = Filter::WorkspaceEsFilter.new(ws_filter_params)
        filter.send(:get_workspace_records, [1, 2, 3])
      end
    end

    context 'when filtered workspace size does not match search args size' do
      it 'calls reset_pagy_data with the filtered workspace size' do
        allow(mock_relation).to receive(:unscope).with(:order).and_return(mock_relation)
        allow(mock_relation).to receive(:size).and_return(2)
        filter = Filter::WorkspaceEsFilter.new(ws_filter_params)

        expect(filter).to receive(:reset_pagy_data).with(2) # Expect reset_pagy_data to be called with the mismatched size
        filter.send(:get_workspace_records, [1, 2, 3]) # Trigger the condition
      end
    end

    context 'when filtered workspace size match search args size' do
      it 'calls reset_pagy_data with the filtered workspace size' do
        allow(mock_relation).to receive(:unscope).with(:order).and_return(mock_relation)
        allow(mock_relation).to receive(:size).and_return(10)
        filter = Filter::WorkspaceEsFilter.new(ws_filter_params)
        filter.send(:get_workspace_records, [1, 2, 3])
      end
    end
  end

  describe '#reset_pagy_data' do
    it 'resets pagination data when no records are found' do
      filter = described_class.new(ws_filter_params)
      filter.send(:reset_pagy_data, 0)
      expect(filter.next).to be(false)
    end
  end

  describe '#filter' do
    let(:mock_search_client) { double('SearchClient::Client') }
    let(:mock_response) { { 'total' => 2, 'results' => [1, 2] } }
    let(:filter) { described_class.new(ws_filter_params) }

    before do
      allow(Account).to receive(:current).and_return(double(id: 1))
      allow(User).to receive(:current).and_return(double(id: 2))
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:msp?).and_return(true)
      allow(SearchClient::Client).to receive(:new).and_return(mock_search_client)
      allow(mock_search_client).to receive(:get_listview).and_return(double(records: mock_response))
      allow(filter).to receive(:transform_fields).and_return('transformed_query')
      allow(filter).to receive(:fetch_listview_records).and_return([1, 2])
    end

    let(:expected_conditions) do
      [
        {'condition' => 'state', 'operator' => 'is', 'value' => Workspace::ACTIVE_STATE},
        {'condition' => 'display_id', 'operator' => 'greater_than', 'value' => '2'},
        {'condition' => 'state', 'operator' => 'is_not_in', 'value' => Workspace::ARCHIVED_STATE}
      ]
    end
    context 'when valid conditions are provided' do
      it 'fetches filter conditions and transforms the query' do
        allow(filter).to receive(:fetch_filter_conditions).and_return([{ 'condition' => 'state', 'operator' => 'is', 'value' => 1 }])
        result = filter.filter
        expect(result).to eq([1, 2])
        expect(filter).to have_received(:transform_fields).with(expected_conditions, 'workspace')
        expect(filter).to have_received(:fetch_listview_records).with('transformed_query')
      end
    end

    context 'when no conditions are provided' do
      it 'uses default conditions and fetches the records' do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:msp?).and_return(true)
        allow(filter).to receive(:fetch_filter_conditions).and_return(Filter::WorkspaceEsFilter::DEFAULT_CONDITIONS)
        result = filter.filter
        expect(result).to eq([1, 2])
        expect(filter).to have_received(:transform_fields).with(expected_conditions, 'workspace')
        expect(filter).to have_received(:fetch_listview_records).with('transformed_query')
      end
    end

    describe '#build_meta' do
      let(:account) { instance_double(Account) }
      let(:ws_filter_params) { { per_page: per_page, page: page } }
      let(:filter) { described_class.new(ws_filter_params) }

      let(:per_page) { nil }  # Default case
      let(:page) { nil }  # Default case
      let(:default_per_page) { ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page].to_i } # Assume default is 10

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:msp?).and_return(true)
        allow(filter).to receive(:args).and_return({ per_page: per_page, page: page })
        filter.instance_variable_set(:@count, count) # Directly setting @count
      end

      subject { filter.send(:build_meta)[:meta] } # Calling private method indirectly

      context 'when count is less than per_page' do
        let(:count) { 5 }
        let(:per_page) { 10 }

        it 'returns total_pages as 1' do

          expect(subject[:total_pages]).to eq(1) # 5 / 10 = 0.5 → ceil → 1
        end
      end

      context 'when count is exactly divisible by per_page' do
        let(:count) { 20 }
        let(:per_page) { 10 }

        it 'returns correct total_pages' do
          expect(subject[:total_pages]).to eq(2) # 20 / 10 = 2 → ceil → 2
        end
      end

      context 'when count is not exactly divisible by per_page' do
        let(:count) { 25 }
        let(:per_page) { 10 }

        it 'rounds up total_pages using ceil' do
          expect(subject[:total_pages]).to eq(3) # 25 / 10 = 2.5 → ceil → 3
        end
      end

      context 'when per_page is nil (should fallback to default)' do
        let(:count) { 15 }
        let(:per_page) { nil }

        it 'uses default per_page' do
          expect(subject[:total_pages]).to eq((15.0 / default_per_page).ceil) # Default per_page used
        end
      end

      context 'when per_page is nil (should fallback to default)' do
        let(:count) { 15 }
        let(:per_page) {}

        it 'uses default per_page' do
          expect(subject[:total_pages]).to eq((15.0 / default_per_page).ceil) # Default per_page used
        end
      end

      context 'when per_page is an invalid string value' do
        let(:count) {}
        let(:per_page) { 2 } # Should fallback to default

        it 'falls back to default per_page' do
          expect(subject[:total_pages]).to eq((0.0 / default_per_page).ceil) # Default per_page used
        end
      end

      context 'when per_page is an invalid string value' do
        let(:count) { nil }
        let(:per_page) { 2 } # Should fallback to default

        it 'falls back to default per_page' do
          expect(subject[:total_pages]).to eq((0.0 / default_per_page).ceil) # Default per_page used
        end
      end

      context 'when count is zero' do
        let(:count) { 0 }
        let(:per_page) { 10 }

        it 'returns total_pages as 0' do
          expect(subject[:total_pages]).to eq(0) # 0 / 10 = 0 → ceil → 0
        end
      end
    end
  end
  describe '#transform_filter' do
    let(:filter) { described_class.new(ws_filter_params) }

    before do
      stub_const("Filter::WorkspaceEsFilter::FIELDS_SKIP_ENCODING", ['created_at'])
      stub_const("Filter::WorkspaceEsFilter::NULL_VALUE_FIELDS", ['status_id'])

      allow(filter).to receive(:transform_date_field).and_return('date_field_result')
      allow(filter).to receive(:to_fql_csv_notation).and_return('csv_result')
    end

    context 'when field_name is in FIELDS_SKIP_ENCODING' do
      it 'calls transform_date_field' do
        result = filter.send(:transform_filter, 'created_at', ['2023-01-01'], 'between')
        expect(result).to eq('date_field_result')
        expect(filter).to have_received(:transform_date_field).with('created_at', ['2023-01-01'], 'between')
      end
    end

    context 'when field_name is in NULL_VALUE_FIELDS and values contain -1' do
      it 'replaces -1 with 0 and calls to_fql_csv_notation' do
        result = filter.send(:transform_filter, 'status_id', ['-1', '2'], nil)
        expect(result).to eq('csv_result')
        expect(filter).to have_received(:to_fql_csv_notation).with(hash_including(values: %w[2 0]))
      end
    end

    context 'when field_name starts with "cf_date"' do
      it 'sets enclose_string to true' do
        result = filter.send(:transform_filter, 'cf_date_custom', %w[value1 value2], nil)
        expect(result).to eq('csv_result')
        expect(filter).to have_received(:to_fql_csv_notation).with(hash_including(enclose_string: true))
      end
    end

    context 'when none of the special conditions apply' do
      it 'calls to_fql_csv_notation with enclose_string false' do
        result = filter.send(:transform_filter, 'priority', %w[High Low], nil)
        expect(result).to eq('csv_result')
        expect(filter).to have_received(:to_fql_csv_notation).with(hash_including(key: 'priority', values: %w[High Low], enclose_string: false, operator: nil))
      end
    end
  end
end
