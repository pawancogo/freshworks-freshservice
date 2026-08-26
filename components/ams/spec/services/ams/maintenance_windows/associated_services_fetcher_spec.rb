# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper')

RSpec.describe Ams::MaintenanceWindows::AssociatedServicesFetcher, type: :service do
  include Change::ChangeWindowsTestHelper
  include Itil::ChangeHelper
  include Itam::AssociatedCisTestHelper

  let(:result_struct) { Ams::BaseAssociatedServicesFetcher::Result }
  let(:page) { 1 }
  let(:per_page) { 30 }

  before do
    @account.enable_itam_powered_from_device42!
  end

  after do
    @account.clear_itam_powered_from_device42!
  end

  describe '#initialize' do
    let(:change_window) { create_change_window({ type: :maintenance_window }) }

    it 'sets page and per_page from arguments' do
      fetcher = described_class.new(change_window: change_window, page: 2, per_page: 10)
      expect(fetcher.page).to eq(2)
      expect(fetcher.per_page).to eq(10)
    end

    it 'uses default page and per_page when nil' do
      fetcher = described_class.new(change_window: change_window, page: nil, per_page: nil)
      expect(fetcher.page).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page])
      expect(fetcher.per_page).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page])
    end

    describe 'pagination normalization' do
      it 'uses default page when zero or negative' do
        default_page = ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]
        expect(described_class.new(change_window: change_window, page: 0, per_page: 10).page).to eq(default_page)
        expect(described_class.new(change_window: change_window, page: -1, per_page: 10).page).to eq(default_page)
      end

      it 'uses default per_page when zero or negative' do
        default_per = ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
        expect(described_class.new(change_window: change_window, page: 1, per_page: 0).per_page).to eq(default_per)
        expect(described_class.new(change_window: change_window, page: 1, per_page: -5).per_page).to eq(default_per)
      end

      it 'coerces string values with #to_i' do
        fetcher = described_class.new(change_window: change_window, page: '2', per_page: '15')
        expect(fetcher.page).to eq(2)
        expect(fetcher.per_page).to eq(15)
      end

      it 'uses defaults when string is non-numeric (to_i is zero)' do
        defaults = ApiConstants::DEFAULT_PAGINATE_OPTIONS
        fetcher = described_class.new(change_window: change_window, page: '', per_page: 'abc')
        expect(fetcher.page).to eq(defaults[:page])
        expect(fetcher.per_page).to eq(defaults[:per_page])
      end
    end
  end

  context 'when change window has no changes' do
    it 'returns 404' do
      change_window = create_change_window({ type: :maintenance_window })
      result = described_class.new(change_window: change_window, page: page, per_page: per_page).call
      expect(result.status).to eq(404)
      expect(result.payload).to be_nil
    end
  end

  describe '#call' do
    # AssociatedCisAndServicesDataRetriever logs User.current.id before impersonating the system user;
    # helper specs do not set User.current by default.
    let(:d42_user) { add_test_agent(@account) }

    before do
      d42_user.make_current
    end

    context 'with one change and two services' do
      let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
      let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

      before do
        create_itam_cmdb_requests([:business_services], change_obj, count: 2)
        @response_body = generate_response(
          change_obj.cmdb_requests.services,
          user_ids: [d42_user.id],
          department_ids: [],
          location_ids: []
        )
        stub_list_config_items_channel_api(@response_body)
      end

      it 'returns 200 and associated_services with change_id, change_display_id, and item fields' do
        result = described_class.new(change_window: maintenance_window, page: 1, per_page: 30).call

        expect(result).to be_a(result_struct)
        expect(result.status).to eq(200)
        list = result.payload[:associated_services]
        expect(list).to be_an(Array)
        expect(list.size).to eq(2)
        list.each do |item|
          expect(item).to include(
            :itam_cmdb_request_id, :item_id, :item_name, :change_id, :change_display_id
          )
          expect(item[:change_id]).to eq(change_obj.id)
          expect(item[:change_display_id]).to eq(change_obj.display_id)
        end
      end
    end

    context 'with two changes, each with one service' do
      let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
      let(:change1) { create_change({ change_window_id: maintenance_window.id }) }
      let(:change2) { create_change({ change_window_id: maintenance_window.id }) }

      before do
        create_itam_cmdb_requests([:business_services], change1, count: 1, item_id_from: 1)
        create_itam_cmdb_requests([:business_services], change2, count: 1, item_id_from: 2)
        all_services = change1.cmdb_requests.services + change2.cmdb_requests.services
        @response_body = generate_response(
          all_services,
          user_ids: [d42_user.id],
          department_ids: [],
          location_ids: []
        )
        stub_list_config_items_channel_api(@response_body)
      end

      it 'merges rows from both changes with correct change_id and change_display_id' do
        result = described_class.new(change_window: maintenance_window, page: 1, per_page: 30).call

        expect(result.status).to eq(200)
        rows = result.payload[:associated_services]
        expect(rows.size).to eq(2)
        expect(rows.map { |r| r[:change_id] }).to contain_exactly(change1.id, change2.id)
        row1 = rows.find { |r| r[:change_id] == change1.id }
        row2 = rows.find { |r| r[:change_id] == change2.id }
        expect(row1[:change_display_id]).to eq(change1.display_id)
        expect(row2[:change_display_id]).to eq(change2.display_id)
      end
    end

    context 'with pagination' do
      let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
      let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

      before do
        create_itam_cmdb_requests([:business_services], change_obj, count: 2)
        @response_body = generate_response(
          change_obj.cmdb_requests.services,
          user_ids: [d42_user.id],
          department_ids: [],
          location_ids: []
        )
        stub_list_config_items_channel_api(@response_body)
      end

      it 'returns one row per page with total_count 2 and total_pages 2 when per_page is 1' do
        result = described_class.new(change_window: maintenance_window, page: 1, per_page: 1).call

        expect(result.status).to eq(200)
        expect(result.payload[:associated_services].size).to eq(1)
        expect(result.payload[:meta][:total_count]).to eq(2)
        expect(result.payload[:meta][:total_pages]).to eq(2)
      end
    end

    context 'when Device42 response is blank' do
      let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
      let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

      before do
        create_itam_cmdb_requests([:business_services], change_obj, count: 1)
        stub_list_config_items_channel_api({})
      end

      it 'returns 404 and nil payload' do
        result = described_class.new(change_window: maintenance_window, page: 1, per_page: 30).call

        expect(result.status).to eq(404)
        expect(result.payload).to be_nil
      end
    end

    context 'when Device42 returns invalid IDs (errors in response)' do
      let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
      let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

      before do
        create_itam_cmdb_requests([:business_services], change_obj, count: 1)
        @response_body = generate_response(
          change_obj.cmdb_requests.services,
          user_ids: [d42_user.id],
          department_ids: [],
          location_ids: []
        )
        @response_body['errors'] = [{ 'category' => 'business_services', 'id' => '999', 'code' => 'not_found', 'msg' => 'Not found' }]
        stub_list_config_items_channel_api(@response_body)
      end

      it 'returns 200 and does not raise; associated_services is present' do
        result = described_class.new(change_window: maintenance_window, page: 1, per_page: 30).call

        expect(result.status).to eq(200)
        expect(result.payload).to have_key(:associated_services)
      end
    end
  end
end
