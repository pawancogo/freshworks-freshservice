# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::AssociatedServicesFetcher, type: :helper do
  include Ticket::TicketsTestHelper
  include Itil::ChangeHelper
  include Itam::AssociatedCisTestHelper

  let(:result_struct) { described_class::Result }

  before do
    @user = add_test_agent(@account)
    @user.make_current
    @account.enable_itam_powered_from_device42!
  end

  after do
    @account.clear_itam_powered_from_device42!
  end

  def create_change_window(params = {})
    change_event = create_change_event(params)
    change_window = FactoryBot.build(:itil_change_window, default_change_window_params(params, change_event))
    change_window.save
    change_window
  end

  def default_change_window_params(params, change_event)
    {
      name: Faker::Lorem.words(number: 10).join(' '),
      description: Faker::Lorem.paragraph,
      start_time: params[:start_time] || Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'),
      end_time: params[:end_time] || (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'),
      account_id: @account.id,
      change_event_id: params[:change_event_id] || change_event.id,
      last_updated_by: params[:last_updated_by] || @account.users.first.id,
      user_list: params[:user_list],
      workspace_id: params[:workspace_id],
      status_page_ref_id: params[:status_page_ref_id],
      alert_suppression: params[:alert_suppression]
    }
  end

  def create_change_event(params = {})
    change_event = FactoryBot.build(:itil_change_event,
      account_id: @account.id,
      event_type: Itil::ChangeEvent::EVENT_TYPES[params[:type]] || Itil::ChangeEvent::EVENT_TYPES[:maintenance_window],
      additional_info: params[:additional_info],
      reminder_info: params[:reminder_info] || { meeting_reminder: { subject: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph } },
      criteria: params[:change_event] ? params[:change_event][:criteria] : nil)
    change_event.save
    change_event
  end

  describe '#initialize' do
    let(:ticket) { create_ticket }

    it 'sets parent, page, and per_page from arguments' do
      fetcher = described_class.new(parent: ticket, page: 2, per_page: 10)
      expect(fetcher.parent).to eq(ticket)
      expect(fetcher.page).to eq(2)
      expect(fetcher.per_page).to eq(10)
    end

    it 'uses default page and per_page when nil' do
      fetcher = described_class.new(parent: ticket, page: nil, per_page: nil)
      expect(fetcher.page).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page])
      expect(fetcher.per_page).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page])
    end

    describe 'pagination normalization' do
      it 'uses default page when zero or negative' do
        default_page = ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]
        expect(described_class.new(parent: ticket, page: 0, per_page: 10).page).to eq(default_page)
        expect(described_class.new(parent: ticket, page: -1, per_page: 10).page).to eq(default_page)
      end

      it 'uses default per_page when zero or negative' do
        default_per = ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
        expect(described_class.new(parent: ticket, page: 1, per_page: 0).per_page).to eq(default_per)
        expect(described_class.new(parent: ticket, page: 1, per_page: -5).per_page).to eq(default_per)
      end

      it 'coerces string values with #to_i' do
        fetcher = described_class.new(parent: ticket, page: '2', per_page: '15')
        expect(fetcher.page).to eq(2)
        expect(fetcher.per_page).to eq(15)
      end

      it 'uses defaults when string is non-numeric (to_i is zero)' do
        defaults = ApiConstants::DEFAULT_PAGINATE_OPTIONS
        fetcher = described_class.new(parent: ticket, page: '', per_page: 'abc')
        expect(fetcher.page).to eq(defaults[:page])
        expect(fetcher.per_page).to eq(defaults[:per_page])
      end
    end
  end

  describe '#call' do

    context 'with a ticket parent' do
      let(:ticket) { create_ticket }

      before do
        create_itam_cmdb_requests([:business_services], ticket, count: 2)
        @response_body = generate_response(
          ticket.cmdb_requests.services,
          user_ids: [@user.id],
          department_ids: [],
          location_ids: []
        )
        stub_list_config_items_channel_api(@response_body)
      end

      it 'returns a Result with status 200 and payload containing associated_services and meta' do
        result = described_class.new(parent: ticket, page: 1, per_page: 30).call

        expect(result).to be_a(result_struct)
        expect(result.status).to eq(200)
        expect(result.payload).to have_key(:associated_services)
        expect(result.payload).to have_key(:meta)
        expect(result.payload[:meta]).to include(:total_count, :per_page, :total_pages)
      end

      it 'returns associated_services array with expected blueprint fields' do
        result = described_class.new(parent: ticket, page: 1, per_page: 30).call

        expect(result.status).to eq(200)
        list = result.payload[:associated_services]
        expect(list).to be_an(Array)
        expect(list.size).to eq(2)
        list.each do |item|
          expect(item).to include(:itam_cmdb_request_id, :item_id, :item_name, :added_by, :created_at, :updated_at)
        end
      end

      it 'uses pagination params in meta' do
        result = described_class.new(parent: ticket, page: 1, per_page: 5).call

        expect(result.status).to eq(200)
        expect(result.payload[:meta][:per_page]).to eq(5)
        expect(result.payload[:meta][:total_count]).to eq(2)
        expect(result.payload[:meta][:total_pages]).to eq(1)
      end
    end

    context 'with a change parent' do
      let(:maintenance_window) { create_change_window({ type: :maintenance_window, last_updated_by: @user.id }) }
      let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

      before do
        create_itam_cmdb_requests([:business_services], change_obj, count: 1)
        @response_body = generate_response(
          change_obj.cmdb_requests.services,
          user_ids: [@user.id],
          department_ids: [],
          location_ids: []
        )
        stub_list_config_items_channel_api(@response_body)
      end

      it 'returns a Result with status 200 and payload for change' do
        result = described_class.new(parent: change_obj, page: 1, per_page: 30).call

        expect(result).to be_a(result_struct)
        expect(result.status).to eq(200)
        expect(result.payload[:associated_services]).to be_an(Array)
        expect(result.payload[:meta][:total_count]).to eq(1)
      end
    end

    context 'when Device42 returns blank response' do
      let(:ticket) { create_ticket }

      before do
        create_itam_cmdb_requests([:business_services], ticket, count: 1)
        stub_list_config_items_channel_api({})
      end

      it 'returns not_found_result with status 404 and nil payload' do
        result = described_class.new(parent: ticket, page: 1, per_page: 30).call

        expect(result).to be_a(result_struct)
        expect(result.status).to eq(404)
        expect(result.payload).to be_nil
      end
    end

    context 'when parent has associated service IDs but Device42 returns no item data for them' do
      let(:ticket) { create_ticket }

      before do
        create_itam_cmdb_requests([:business_services], ticket, count: 1)
        # Stub D42 with empty business_services so enrich drops the request (no item_data)
        stub_list_config_items_channel_api({ 'business_services' => [] }.with_indifferent_access)
      end

      it 'returns status 200 with empty associated_services and meta total_count 1' do
        result = described_class.new(parent: ticket, page: 1, per_page: 30).call

        expect(result.status).to eq(200)
        expect(result.payload[:associated_services]).to eq([])
        expect(result.payload[:meta][:total_count]).to eq(1)
        expect(result.payload[:meta][:total_pages]).to eq(1)
      end
    end

    context 'when Device42 returns invalid IDs (errors in response)' do
      let(:ticket) { create_ticket }

      before do
        create_itam_cmdb_requests([:business_services], ticket, count: 1)
        @response_body = generate_response(
          ticket.cmdb_requests.services,
          user_ids: [@user.id],
          department_ids: [],
          location_ids: []
        )
        @response_body['errors'] = [{ 'category' => 'business_services', 'id' => '999', 'code' => 'not_found', 'msg' => 'Not found' }]
        stub_list_config_items_channel_api(@response_body)
      end

      it 'returns 200 and logs invalid IDs' do
        result = described_class.new(parent: ticket, page: 1, per_page: 30).call

        expect(result.status).to eq(200)
        expect(result.payload).to have_key(:associated_services)
      end
    end
  end
end
