# frozen_string_literal: true

require 'spec_helper'

# Load explicitly so SimpleCov attributes coverage to this file when running lib specs.
require Rails.root.join('lib/adjacent_items_helper_methods')

RSpec.describe AdjacentItemsHelperMethods, type: :lib do
  let(:test_controller_class) do
    Class.new do
      include AdjacentItemsHelperMethods

      attr_accessor :controller_name, :params, :cookies, :session, :current_account, :current_user
      attr_writer :action_name

      def initialize
        @params = {}
        @cookies = {}
        @session = {}
        @controller_name = 'tickets'
      end

      def current_action?(action)
        @action_name == action
      end

      def private_index_action?
        @private_index_action || false
      end

      def count_only?
        @count_only || false
      end
    end
  end

  let(:controller) { test_controller_class.new }
  let(:account) { double('Account', id: 1) }
  let(:user) { double('User', id: 1) }
  let(:session_id) { 'test_session_123' }

  before do
    controller.current_account = account
    controller.current_user = user
    controller.session[:session_id] = session_id
    controller.controller_name = 'tickets'
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
  end

  describe '#set_adjacent_items?' do
    context 'when primary_check is true and error_msg is blank' do
      it 'returns true for filtered_index action' do
        controller.action_name = 'filtered_index'
        controller.instance_variable_set(:@error_msg, nil)
        allow(controller).to receive(:wlm_filter?).and_return(false)

        expect(controller.set_adjacent_items?).to be true
      end

      it 'returns true for private_index_action without count_only' do
        controller.action_name = 'other_action'
        allow(controller).to receive(:private_index_action?).and_return(true)
        allow(controller).to receive(:count_only?).and_return(false)
        allow(controller).to receive(:wlm_filter?).and_return(false)
        controller.instance_variable_set(:@error_msg, nil)

        expect(controller.set_adjacent_items?).to be true
      end
    end

    context 'when primary_check is false' do
      it 'returns false when action is not filtered_index and private_index is false' do
        controller.action_name = 'show'
        allow(controller).to receive(:private_index_action?).and_return(false)
        allow(controller).to receive(:wlm_filter?).and_return(false)
        controller.instance_variable_set(:@error_msg, nil)

        expect(controller.set_adjacent_items?).to be false
      end

      it 'returns false when private_index is true but count_only is true' do
        controller.action_name = 'index'
        allow(controller).to receive(:private_index_action?).and_return(true)
        allow(controller).to receive(:count_only?).and_return(true)
        allow(controller).to receive(:wlm_filter?).and_return(false)
        controller.instance_variable_set(:@error_msg, nil)

        expect(controller.set_adjacent_items?).to be false
      end
    end

    context 'when wlm_filter? returns true' do
      it 'returns false' do
        controller.action_name = 'filtered_index'
        allow(controller).to receive(:wlm_filter?).and_return(true)
        controller.instance_variable_set(:@error_msg, nil)

        expect(controller.set_adjacent_items?).to be false
      end
    end

    context 'when error_msg is present' do
      it 'returns false' do
        controller.action_name = 'filtered_index'
        controller.instance_variable_set(:@error_msg, 'Error message')
        allow(controller).to receive(:wlm_filter?).and_return(false)

        expect(controller.set_adjacent_items?).to be false
      end
    end
  end

  describe '#set_adjacent_items' do
    context 'when @items is blank' do
      it 'returns early without calling clear_adjacent_items' do
        controller.instance_variable_set(:@items, nil)
        expect(controller).not_to receive(:clear_adjacent_items)

        controller.set_adjacent_items
      end
    end

    context 'when @items is present' do
      let(:item1) { double('Item', display_id: '1') }
      let(:item2) { double('Item', display_id: '2') }
      let(:items) { [item1, item2] }

      it 'clears adjacent items and pushes display_ids to redis' do
        controller.instance_variable_set(:@items, items)
        allow(controller).to receive(:clear_adjacent_items)
        allow(controller).to receive(:redis_adjacents_key).and_return('test_key')
        allow(controller).to receive(:tickets_list_push)

        controller.set_adjacent_items

        expect(controller).to have_received(:clear_adjacent_items)
        expect(controller).to have_received(:tickets_list_push).with('test_key', %w[1 2])
      end
    end
  end

  describe '#find_adjacent_item' do
    it 'returns redis result when present' do
      allow(controller).to receive(:find_item_in_redis).with(:next).and_return('2')
      allow(controller).to receive(:find_from_db)

      expect(controller.find_adjacent_item(:next)).to eq('2')
      expect(controller).not_to have_received(:find_from_db)
    end

    it 'falls back to find_from_db when redis returns nil' do
      allow(controller).to receive(:find_item_in_redis).with(:prev).and_return(nil)
      allow(controller).to receive(:find_from_db).with(:prev).and_return('1')

      expect(controller.find_adjacent_item(:prev)).to eq('1')
    end
  end

  describe '#module_type' do
    it 'returns singularized controller_name' do
      controller.controller_name = 'tickets'
      expect(controller.send(:module_type)).to eq('ticket')
    end

    it 'memoizes the result' do
      controller.controller_name = 'changes'
      result1 = controller.send(:module_type)
      controller.controller_name = 'tickets'
      result2 = controller.send(:module_type)
      expect(result1).to eq(result2)
      expect(result1).to eq('change')
    end
  end

  describe '#filter_strategy_hash' do
    it 'returns filter strategy for ticket module' do
      controller.controller_name = 'tickets'
      result = controller.send(:filter_strategy_hash)
      expect(result).to be_a(Hash)
      expect(result[:default_filter_name]).to eq('new_and_my_open')
    end

    it 'returns filter strategy for change module' do
      controller.controller_name = 'changes'
      result = controller.send(:filter_strategy_hash)
      expect(result).to be_a(Hash)
      expect(result[:default_filter_name]).to eq('my_open')
    end

    it 'memoizes the result' do
      controller.controller_name = 'tickets'
      result1 = controller.send(:filter_strategy_hash)
      controller.controller_name = 'changes'
      result2 = controller.send(:filter_strategy_hash)
      expect(result1).to eq(result2)
    end
  end

  describe '#wlm_filter?' do
    it 'returns true when filter_name is wlm' do
      controller.params[:filter_name] = 'wlm'
      expect(controller.send(:wlm_filter?)).to be true
    end

    it 'returns false when filter_name is not wlm' do
      controller.params[:filter_name] = 'other_filter'
      expect(controller.send(:wlm_filter?)).to be false
    end
  end

  describe '#default_filter_name' do
    it 'returns default filter name from filter_strategy_hash' do
      controller.controller_name = 'tickets'
      expect(controller.send(:default_filter_name)).to eq('new_and_my_open')
    end
  end

  describe '#clear_adjacent_items' do
    it 'removes redis keys for adjacents and meta' do
      allow(controller).to receive(:redis_adjacents_key).and_return('adj_key')
      allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
      allow(controller).to receive(:remove_tickets_redis_key)

      controller.send(:clear_adjacent_items)

      expect(controller).to have_received(:remove_tickets_redis_key).with(%w[adj_key meta_key])
    end
  end

  describe '#redis_adjacents_key' do
    it 'calls prepare_redis_key with ticket ADJACENTS template' do
      allow(controller).to receive(:prepare_redis_key).and_call_original
      key = controller.send(:redis_adjacents_key)
      expect(key).to eq("TICKET_ADJACENTS:1:1:#{session_id}")
      expect(controller).to have_received(:prepare_redis_key)
    end
  end

  describe '#redis_adjacents_meta_key' do
    it 'prepares redis meta key' do
      allow(controller).to receive(:prepare_redis_key).and_return('prepared_meta_key')

      controller.send(:redis_adjacents_meta_key)
      expect(controller).to have_received(:prepare_redis_key)
    end
  end

  describe '#redis_filters_key' do
    it 'prepares redis filters key' do
      allow(controller).to receive(:prepare_redis_key).and_return('prepared_filters_key')

      controller.send(:redis_filters_key)
      expect(controller).to have_received(:prepare_redis_key)
    end
  end

  describe '#prepare_redis_key' do
    it 'formats key template with account_id, user_id, and session_id' do
      key_template = 'TEST_KEY:%{account_id}:%{user_id}:%{session_id}'
      result = controller.send(:prepare_redis_key, key_template)
      expect(result).to eq("TEST_KEY:1:1:#{session_id}")
    end
  end

  describe '#find_item_in_redis' do
    context 'when items_adjacents_list is blank' do
      it 'returns nil' do
        allow(controller).to receive(:items_adjacents_list).and_return([])
        controller.instance_variable_set(:@item, double('Item', display_id: '1'))

        expect(controller.send(:find_item_in_redis, :next)).to be_nil
      end
    end

    context 'when item is not found in list' do
      it 'returns nil when index is nil' do
        allow(controller).to receive(:items_adjacents_list).and_return(%w[2 3])
        controller.instance_variable_set(:@item, double('Item', display_id: '1'))

        expect(controller.send(:find_item_in_redis, :next)).to be_nil
      end
    end

    context 'when item is found and next index is within bounds' do
      it 'returns the next item' do
        allow(controller).to receive(:items_adjacents_list).and_return(%w[1 2 3])
        controller.instance_variable_set(:@item, double('Item', display_id: '1'))
        allow(controller).to receive(:item_within_bounds?).and_return(true)

        expect(controller.send(:find_item_in_redis, :next)).to eq('2')
      end

      it 'returns the previous item using SWITCHES[:prev]' do
        allow(controller).to receive(:items_adjacents_list).and_return(%w[1 2 3])
        controller.instance_variable_set(:@item, double('Item', display_id: '2'))

        expect(controller.send(:find_item_in_redis, :prev)).to eq('1')
      end
    end

    context 'when item is found but next index is out of bounds' do
      it 'calls find_item_in_adjacent_pages' do
        allow(controller).to receive(:items_adjacents_list).and_return(%w[1 2])
        controller.instance_variable_set(:@item, double('Item', display_id: '2'))
        allow(controller).to receive(:item_within_bounds?).and_return(false)
        allow(controller).to receive(:find_item_in_adjacent_pages).and_return('3')

        result = controller.send(:find_item_in_redis, :next)
        expect(result).to eq('3')
        expect(controller).to have_received(:find_item_in_adjacent_pages).with(:next)
      end
    end
  end

  describe '#item_within_bounds?' do
    before do
      allow(controller).to receive(:items_adjacents_list).and_return(%w[1 2 3])
    end

    it 'returns true for valid index' do
      expect(controller.send(:item_within_bounds?, 1)).to be true
    end

    it 'returns false for negative index' do
      expect(controller.send(:item_within_bounds?, -1)).to be false
    end

    it 'returns false for index equal to size' do
      expect(controller.send(:item_within_bounds?, 3)).to be false
    end

    it 'returns true for index 0' do
      expect(controller.send(:item_within_bounds?, 0)).to be true
    end
  end

  describe '#find_item_in_adjacent_pages' do
    context 'when filter_params is blank' do
      it 'returns nil' do
        allow(controller).to receive(:get_items_criteria).and_return(nil)

        expect(controller.send(:find_item_in_adjacent_pages, :next)).to be_nil
      end
    end

    context 'when direction is prev and page is 1' do
      it 'returns NO_ADJACENT_ITEMS_FLAG' do
        allow(controller).to receive(:get_items_criteria).and_return({ page: 1 })

        expect(controller.send(:find_item_in_adjacent_pages, :prev))
          .to eq(AdjacentItemsHelperConstants::NO_ADJACENT_ITEMS_FLAG)
      end
    end

    context 'when direction is prev and page is blank' do
      it 'returns NO_ADJACENT_ITEMS_FLAG' do
        allow(controller).to receive(:get_items_criteria).and_return({ page: nil })

        expect(controller.send(:find_item_in_adjacent_pages, :prev))
          .to eq(AdjacentItemsHelperConstants::NO_ADJACENT_ITEMS_FLAG)
      end
    end

    context 'when new_page is calculated and items are found' do
      let(:items) { [double('Item', display_id: '3'), double('Item', display_id: '4')] }
      let(:filter_params) { { page: 2 } }

      before do
        allow(controller).to receive(:get_items_criteria).and_return(filter_params)
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"next":"2"}')
        allow(controller).to receive(:fetch_adj_items_from_search).and_return(items)
        allow(controller).to receive(:redis_adjacents_key).and_return('adj_key')
        allow(controller).to receive(:tickets_list_push)
        allow(controller).to receive(:set_tickets_redis_key)
        allow(items).to receive(:first).and_return(items.first)
        allow(items.first).to receive(:display_id).and_return('3')
      end

      it 'fetches items, updates redis, and returns display_id' do
        result = controller.send(:find_item_in_adjacent_pages, :next)
        expect(controller).to have_received(:fetch_adj_items_from_search)
        expect(controller).to have_received(:tickets_list_push)
        expect(controller).to have_received(:set_tickets_redis_key)
        expect(result).to eq('3')
      end
    end

    context 'when fetch_adj_items_from_search returns no items' do
      before do
        allow(controller).to receive(:get_items_criteria).and_return({ page: 2 })
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"next":"2"}')
        allow(controller).to receive(:fetch_adj_items_from_search).and_return([])
      end

      it 'returns nil' do
        expect(controller.send(:find_item_in_adjacent_pages, :next)).to be_nil
      end
    end

    context 'when direction is prev and items are found' do
      let(:items) { [double('Item', display_id: '3'), double('Item', display_id: '4')] }
      let(:filter_params) { { page: 2 } }

      before do
        allow(controller).to receive(:get_items_criteria).and_return(filter_params)
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"prev":"2"}')
        allow(controller).to receive(:fetch_adj_items_from_search).and_return(items)
        allow(controller).to receive(:redis_adjacents_key).and_return('adj_key')
        allow(controller).to receive(:tickets_list_push)
        allow(controller).to receive(:set_tickets_redis_key)
      end

      it 'reverses list for prev, pushes with left side, returns last item display_id' do
        result = controller.send(:find_item_in_adjacent_pages, :prev)
        expect(controller).to have_received(:tickets_list_push).with('adj_key', %w[4 3], 'left')
        expect(result).to eq('4')
      end
    end

    context 'when new_page is not positive after calculation' do
      before do
        allow(controller).to receive(:get_items_criteria).and_return({ page: 2 })
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"prev":"1"}')
        allow(controller).to receive(:fetch_adj_items_from_search)
      end

      it 'does not fetch or update redis and returns nil' do
        result = controller.send(:find_item_in_adjacent_pages, :prev)
        expect(controller).not_to have_received(:fetch_adj_items_from_search)
        expect(result).to be_nil
      end
    end

    context 'when adjacent meta is empty json and page defaults from filter_params' do
      let(:items) { [double('Item', display_id: '5')] }

      before do
        allow(controller).to receive(:get_items_criteria).and_return({ filter_name: 'all' })
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).with('meta_key').and_return('{}')
        allow(controller).to receive(:fetch_adj_items_from_search).and_return(items)
        allow(controller).to receive(:redis_adjacents_key).and_return('adj_key')
        allow(controller).to receive(:tickets_list_push)
        allow(controller).to receive(:set_tickets_redis_key)
        allow(items).to receive(:first).and_return(items.first)
        allow(items.first).to receive(:display_id).and_return('5')
      end

      it 'uses page 1 from filter_params when meta has no direction key' do
        result = controller.send(:find_item_in_adjacent_pages, :next)
        expect(controller).to have_received(:fetch_adj_items_from_search).with(hash_including(page: 2))
        expect(result).to eq('5')
      end
    end

    context 'when meta JSON has null for direction page' do
      before do
        allow(controller).to receive(:get_items_criteria).and_return({ page: 2 })
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"next":null}')
        allow(controller).to receive(:fetch_adj_items_from_search)
      end

      it 'returns nil when current_page is nil so new_page is never set' do
        expect(controller.send(:find_item_in_adjacent_pages, :next)).to be_nil
        expect(controller).not_to have_received(:fetch_adj_items_from_search)
      end
    end

    context 'when search service raises an error' do
      let(:error) { SearchService::Errors::RequestTimedOutException.new('Timeout') }

      before do
        allow(controller).to receive(:get_items_criteria).and_return({ page: 2 })
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"next":"2"}')
        allow(controller).to receive(:fetch_adj_items_from_search).and_raise(error)
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'logs error and returns nil' do
        result = controller.send(:find_item_in_adjacent_pages, :next)
        expect(Rails.logger).to have_received(:error)
        expect(NewRelic::Agent).to have_received(:notice_error)
        expect(result).to be_nil
      end
    end

    context 'when SearchClient raises RequestTimedOutException' do
      let(:error) { SearchClient::Errors::RequestTimedOutException.new('client timeout') }

      before do
        allow(controller).to receive(:get_items_criteria).and_return({ page: 2 })
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"next":"2"}')
        allow(controller).to receive(:fetch_adj_items_from_search).and_raise(error)
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'logs and notifies NewRelic' do
        expect(controller.send(:find_item_in_adjacent_pages, :next)).to be_nil
        expect(NewRelic::Agent).to have_received(:notice_error)
      end
    end

    context 'when SearchService raises ServiceUnavailableException' do
      let(:error) { SearchService::Errors::ServiceUnavailableException.new('unavailable') }

      before do
        allow(controller).to receive(:get_items_criteria).and_return({ page: 2 })
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"next":"2"}')
        allow(controller).to receive(:fetch_adj_items_from_search).and_raise(error)
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'rescues and returns nil' do
        expect(controller.send(:find_item_in_adjacent_pages, :next)).to be_nil
      end
    end

    context 'when SearchService raises ServerNotUpException' do
      let(:error) { SearchService::Errors::ServerNotUpException.new('down') }

      before do
        allow(controller).to receive(:get_items_criteria).and_return({ page: 2 })
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"next":"2"}')
        allow(controller).to receive(:fetch_adj_items_from_search).and_raise(error)
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'rescues and returns nil' do
        expect(controller.send(:find_item_in_adjacent_pages, :next)).to be_nil
      end
    end

    context 'when SearchService raises GatewayTimeoutException' do
      let(:error) { SearchService::Errors::GatewayTimeoutException.new('gateway timeout') }

      before do
        allow(controller).to receive(:get_items_criteria).and_return({ page: 2 })
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"next":"2"}')
        allow(controller).to receive(:fetch_adj_items_from_search).and_raise(error)
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'rescues and returns nil' do
        expect(controller.send(:find_item_in_adjacent_pages, :next)).to be_nil
      end
    end

    context 'when Circuitbox raises ServiceFailureError' do
      before do
        allow(controller).to receive(:get_items_criteria).and_return({ page: 2 })
        allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return('{"next":"2"}')
        underlying = StandardError.new('underlying')
        underlying.set_backtrace(['spec/adjacent_items_helper_spec.rb:1'])
        allow(controller).to receive(:fetch_adj_items_from_search).and_raise(
          Circuitbox::ServiceFailureError.new('circuit', underlying)
        )
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'logs and notifies NewRelic' do
        result = controller.send(:find_item_in_adjacent_pages, :next)
        expect(Rails.logger).to have_received(:error)
        expect(NewRelic::Agent).to have_received(:notice_error)
        expect(result).to be_nil
      end
    end
  end

  describe '#get_items_criteria' do
    context 'when filter_params exist in redis' do
      let(:redis_data) { '{"filter_name":"test_filter","data_hash":"{\\"key\\":\\"value\\"}"}' }

      before do
        allow(controller).to receive(:redis_filters_key).and_return('filters_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return(redis_data)
      end

      it 'parses and returns filter_params from redis' do
        result = controller.send(:get_items_criteria)
        expect(result).to be_a(Hash)
        expect(result[:filter_name]).to eq('test_filter')
      end

      it 'parses nested data_hash if present as string' do
        result = controller.send(:get_items_criteria)
        expect(result[:data_hash]).to be_a(Hash)
      end
    end

    context 'when redis payload includes advanced_data_hash as JSON string' do
      let(:redis_data) do
        {
          'filter_name' => 'saved',
          'data_hash' => '{"k":"v"}',
          'advanced_data_hash' => '{"x":"y"}'
        }.to_json
      end

      before do
        allow(controller).to receive(:redis_filters_key).and_return('filters_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return(redis_data)
      end

      it 'parses advanced_data_hash and symbolizes keys' do
        result = controller.send(:get_items_criteria)
        expect(result[:advanced_data_hash]).to eq({ x: 'y' })
      end
    end

    context 'when filter_params do not exist in redis' do
      before do
        allow(controller).to receive(:redis_filters_key).and_return('filters_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return(nil)
        allow(controller).to receive(:filter_strategy_hash).and_return({ filter_cookie_key_name: 'filter_name' })
        controller.cookies['filter_name'] = 'my_open'
      end

      it 'reads from cookies and returns filter_params' do
        expect(controller.send(:get_items_criteria)).to eq({ filter_name: 'my_open' })
      end
    end

    context 'when cookie filter_name is numeric' do
      let(:item_filter) do
        double('Filter', id: 123, data: { data_hash: {}, advanced_data_hash: {} }, attributes: { 'data' => { 'foo' => 'bar' } })
      end

      before do
        allow(controller).to receive(:redis_filters_key).and_return('filters_key')
        allow(controller).to receive(:get_tickets_redis_key).and_return(nil)
        allow(controller).to receive(:filter_strategy_hash).and_return({ filter_cookie_key_name: 'filter_name', filter_method: :ticket_filters })
        controller.cookies['filter_name'] = '123'
        allow(controller.current_account).to receive(:ticket_filters).and_return(double('Relation', find_by: item_filter))
        allow(item_filter).to receive(:query_hash=)
        allow(item_filter).to receive(:advanced_query_hash=)
      end

      it 'fetches filter from account and merges attributes' do
        result = controller.send(:get_items_criteria)
        expect(result).to be_a(Hash)
        expect(controller.current_account).to have_received(:ticket_filters)
      end
    end

    it 'memoizes the result' do
      allow(controller).to receive(:redis_filters_key).and_return('filters_key')
      allow(controller).to receive(:get_tickets_redis_key).and_return('{"filter_name":"test"}')

      result1 = controller.send(:get_items_criteria)
      result2 = controller.send(:get_items_criteria)
      expect(result1).to eq(result2)
    end
  end

  describe '#decode_stringified_json_filter_fields!' do
    it 'parses string data_hash and advanced_data_hash' do
      filter_params = {
        'data_hash' => '{"status":"open"}',
        'advanced_data_hash' => '{"a":"b"}'
      }
      controller.send(:decode_stringified_json_filter_fields!, filter_params)
      expect(filter_params['data_hash']).to eq('status' => 'open')
      expect(filter_params['advanced_data_hash']).to eq({ a: 'b' })
    end

    it 'does not parse data_hash when it is already a Hash' do
      existing = { 'status' => 'open' }
      filter_params = { 'data_hash' => existing }
      controller.send(:decode_stringified_json_filter_fields!, filter_params)
      expect(filter_params['data_hash']).to be(existing)
    end

    it 'does not parse advanced_data_hash when it is already a Hash' do
      filter_params = { 'advanced_data_hash' => { a: 'b' } }
      controller.send(:decode_stringified_json_filter_fields!, filter_params)
      expect(filter_params['advanced_data_hash']).to eq({ a: 'b' })
    end
  end

  describe '#build_adjacent_filter_params_from_cookie' do
    before do
      allow(controller).to receive(:filter_strategy_hash).and_return(
        filter_cookie_key_name: 'filter_name',
        filter_method: :ticket_filters
      )
    end

    it 'returns nil when cookie filter name is blank' do
      controller.cookies['filter_name'] = nil
      expect(controller.send(:build_adjacent_filter_params_from_cookie)).to be_nil
    end

    it 'returns only filter_name when cookie is non-numeric text' do
      controller.cookies['filter_name'] = 'my_saved_filter'
      expect(controller.send(:build_adjacent_filter_params_from_cookie)).to eq({ filter_name: 'my_saved_filter' })
    end

    context 'when cookie is numeric but saved filter is not found' do
      before do
        controller.cookies['filter_name'] = '456'
        allow(controller.current_account).to receive(:ticket_filters).and_return(double('Relation', find_by: nil))
      end

      it 'returns filter_params with filter_name only' do
        expect(controller.send(:build_adjacent_filter_params_from_cookie)).to eq({ filter_name: '456' })
      end
    end

    context 'when cookie is numeric and filter exists' do
      let(:item_filter) do
        double(
          'Filter',
          id: 789,
          data: { data_hash: { 'q' => '1' }, advanced_data_hash: { 'adv' => '2' } },
          attributes: { 'data' => { 'data_hash' => { 'merged' => true } } }
        )
      end

      before do
        controller.cookies['filter_name'] = '789'
        allow(controller.current_account).to receive(:ticket_filters).and_return(double('Relation', find_by: item_filter))
        allow(item_filter).to receive(:query_hash=)
        allow(item_filter).to receive(:advanced_query_hash=)
      end

      it 'merges filter data into params' do
        result = controller.send(:build_adjacent_filter_params_from_cookie)
        expect(result[:filter_name]).to eq('789')
        expect(result['data_hash']).to eq({ 'merged' => true })
      end
    end
  end

  describe '#get_adjacent_meta_data' do
    before do
      allow(controller).to receive(:redis_adjacents_meta_key).and_return('meta_key')
    end

    it 'returns empty hash when redis has no meta' do
      allow(controller).to receive(:get_tickets_redis_key).with('meta_key').and_return(nil)

      expect(controller.send(:get_adjacent_meta_data)).to eq({})
    end

    it 'parses JSON when meta is present' do
      allow(controller).to receive(:get_tickets_redis_key).with('meta_key').and_return('{"next":"2"}')

      expect(controller.send(:get_adjacent_meta_data)).to eq('next' => '2')
    end
  end

  describe '#filter_name_from_cookie' do
    it 'memoizes cookie lookup for tickets' do
      allow(controller).to receive(:filter_strategy_hash).and_return(filter_cookie_key_name: 'filter_name')
      controller.cookies['filter_name'] = 'saved'

      expect(controller.send(:filter_name_from_cookie)).to eq('saved')
      controller.cookies['filter_name'] = 'other'
      expect(controller.send(:filter_name_from_cookie)).to eq('saved')
    end

    it 'uses changes_filter_name for change controller' do
      change_ctrl = test_controller_class.new
      change_ctrl.current_account = account
      change_ctrl.current_user = user
      change_ctrl.session[:session_id] = session_id
      change_ctrl.controller_name = 'changes'
      change_ctrl.cookies['changes_filter_name'] = 'my_open'

      expect(change_ctrl.send(:filter_name_from_cookie)).to eq('my_open')
    end
  end

  describe '#no_adjacent_items_available?' do
    it 'is false for next direction even on first page' do
      expect(controller.send(:no_adjacent_items_available?, :next, { page: 1 })).to be false
    end

    it 'is false for prev when page is greater than 1' do
      expect(controller.send(:no_adjacent_items_available?, :prev, { page: 2 })).to be false
    end

    it 'is true for prev when page is 1' do
      expect(controller.send(:no_adjacent_items_available?, :prev, { page: 1 })).to be true
    end
  end

  describe '#fetch_adj_items_from_search' do
    let(:filter_params) { { filter_name: 'test' } }
    let(:filter_class) { double('FilterClass') }
    let(:filter_instance) { double('FilterInstance') }

    before do
      controller.controller_name = 'tickets'
      allow(controller).to receive(:filter_strategy_hash).and_return({ class: filter_class })
      allow(filter_class).to receive(:new).and_return(filter_instance)
      allow(filter_instance).to receive(:filter).and_return([double('Item')])
    end

    it 'creates filter instance and calls filter' do
      controller.send(:fetch_adj_items_from_search, filter_params)
      expect(filter_class).to have_received(:new).with(hash_including(type: 'ticket'))
      expect(filter_instance).to have_received(:filter).with(false)
    end

    it 'sets advanced_data_hash flag when present' do
      filter_params[:advanced_data_hash] = { key: 'value' }
      controller.send(:fetch_adj_items_from_search, filter_params)
      expect(filter_instance).to have_received(:filter).with(true)
    end

    it 'uses change module_type when controller is changes' do
      controller.controller_name = 'changes'
      allow(controller).to receive(:filter_strategy_hash).and_return({ class: filter_class })
      controller.send(:fetch_adj_items_from_search, filter_params)
      expect(filter_class).to have_received(:new).with(hash_including(type: 'change'))
    end
  end

  describe '#items_adjacents_list' do
    it 'returns ticket_list_members for redis key' do
      allow(controller).to receive(:redis_adjacents_key).and_return('adj_key')
      allow(controller).to receive(:ticket_list_members).and_return(%w[1 2])

      result = controller.send(:items_adjacents_list)
      expect(result).to eq(%w[1 2])
      expect(controller).to have_received(:ticket_list_members).with('adj_key')
    end

    it 'memoizes the result' do
      allow(controller).to receive(:redis_adjacents_key).and_return('adj_key')
      allow(controller).to receive(:ticket_list_members).and_return(['1'])

      result1 = controller.send(:items_adjacents_list)
      result2 = controller.send(:items_adjacents_list)
      expect(result1).to eq(result2)
    end
  end

  describe '#find_from_db' do
    let(:filter_class) { double('FilterClass') }
    let(:filter_instance) { double('FilterInstance') }
    let(:query_hash) { { status: 'open' } }
    let(:association) { double('Association') }
    let(:permissible_scope) { double('PermissibleScope') }
    let(:filtered_scope) { double('FilteredScope') }
    let(:where_scope) { double('WhereScope') }
    let(:next_item) { double('Item', display_id: '2') }
    let(:current_item) { double('Item', id: 100, display_id: '1') }

    before do
      controller.controller_name = 'tickets'
      controller.instance_variable_set(:@item, current_item)
      allow(controller).to receive(:filter_strategy_hash).and_return({
        filter_cookie_key_name: 'filter_name',
        default_search_filter: filter_class,
        get_search_filter_params: 'default_filter',
        default_filter_name: 'new_and_my_open',
        model_association_name: 'tickets'
      })
      controller.cookies['filter_name'] = 'new_and_my_open'
      allow(filter_class).to receive(:new).and_return(filter_instance)
      allow(filter_instance).to receive(:default_filter).and_return(query_hash)
      allow(controller.current_account).to receive(:tickets).and_return(association)
      allow(association).to receive(:permissible).and_return(permissible_scope)
      allow(permissible_scope).to receive(:filter_records).and_return(filtered_scope)
      allow(filtered_scope).to receive(:where).and_return(where_scope)
      allow(where_scope).to receive(:first).and_return(next_item)
      allow(where_scope).to receive(:last).and_return(next_item)
    end

    context 'when cookie_filter_name matches default_filter_name' do
      it 'returns display_id of next item' do
        expect(controller.send(:find_from_db, :next)).to eq('2')
      end

      it 'uses last for prev direction' do
        allow(where_scope).to receive(:last).and_return(next_item)
        expect(controller.send(:find_from_db, :prev)).to eq('2')
      end
    end

    context 'when cookie_filter_name does not match default_filter_name' do
      it 'returns NO_ADJACENT_ITEMS_FLAG' do
        controller.cookies['filter_name'] = 'other_filter'
        expect(controller.send(:find_from_db, :next)).to eq(AdjacentItemsHelperConstants::NO_ADJACENT_ITEMS_FLAG)
      end
    end

    context 'when next_item is nil' do
      it 'returns NO_ADJACENT_ITEMS_FLAG' do
        allow(where_scope).to receive(:first).and_return(nil)
        expect(controller.send(:find_from_db, :next)).to eq(AdjacentItemsHelperConstants::NO_ADJACENT_ITEMS_FLAG)
      end
    end

    context 'when default_filter returns an array query_hash' do
      let(:query_array) { [{ 'status' => 'open' }] }

      before do
        allow(filter_instance).to receive(:default_filter).and_return(query_array)
      end

      it 'passes a duplicate of the array as data_hash' do
        controller.send(:find_from_db, :next)
        expect(permissible_scope).to have_received(:filter_records).with(
          params: hash_including(data_hash: query_array),
          filter: filter_class
        )
      end
    end
  end
end
