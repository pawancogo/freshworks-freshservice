# frozen_string_literal: true

require 'spec_helper'
require_relative '../../components/change/spec/helpers/change/change_window_test_helper'

describe Export::CalendarExporter do
  setup :activate_authlogic
  include Itil::ChangeHelper
  include Change::ChangeWindowsTestHelper

  context 'ics export' do

    before_all do
      @account.reload
    end

    class Response
      attr_accessor :code, :body, :status

      def initialize(code = 200, body = {}, status = 200)
        @code = code
        @body = body
        @status = status
      end
    end

    before do
      @module_type = 'change'
      login_admin
      @change_ids = []
      n = 5
      n.times do
        change = create_change(planned_start_date: Time.zone.now.beginning_of_day, planned_end_date: Time.zone.now.end_of_day)
        @change_ids << change.id
      end
      Sidekiq::Worker.clear_all
    end

    def ics_export_params
      @start_date = Date.parse((Time.current - 1.day).to_s).strftime('%d %b, %Y')
      @end_date = Date.parse((Time.current).to_s).strftime('%d %b, %Y')

      {
        data_hash: '[{"value":"six_months","condition":"created_at","operator":"is_greater_than"}]',
        date_filter: '30',
        end_date: @end_date,
        export_fields: {'display_id' => 'Change Id', 'priority_name' => 'Priority', 'status_name' => 'Status', 'subject' => 'Subject'},
        export_type: 'change',
        filter: %w[maintenance_window blackout_window cab_meeting itil_changes],
        start_date: @start_date,
        state_filter: 'created_at',
        controller: 'itil_export',
        action: 'export_ics',
        exporter_type: 'calendar',
        format: 'ics',
        notice_message: 'Your change data will be sent to your email shortly!',
        current_user_id: Account.current.id,
        host: Account.current.full_domain,
        protocol: 'https'
      }
    end

    def search_response
      result_hash = { 'total' => @change_ids.count, 'results' => @change_ids }.to_json
      req_client = Response.new(200, result_hash, 200)
      return req_client
    end

    def empty_search_response
      result_hash = { 'total' => 0, 'results' => [] }.to_json
      req_client = Response.new(200, result_hash, 200)
      return req_client
    end

    it 'should fetch data from search client with adv filter' do
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(search_response)))
      es_data = Change::CalendarExport::Ics.new(ics_export_params, @start_date, @end_date).fetch_es_items
      expect(es_data.size).to eq(@change_ids.size)
    end

    it 'should fetch data from search client based on adv filter with data hash' do
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(search_response)))
      ics_export_params[:advanced_data_hash] = '{"all":[{"value":"six_months","condition":"created_at","operator":"is_greater_than"}]}'
      ics_export_params[:data_hash] = ''
      es_data = Change::CalendarExport::Ics.new(ics_export_params, @start_date, @end_date).fetch_es_items
      expect(es_data.size).to eq(@change_ids.size)
    end

    it 'should fetch data based on adv filter with data hash including changes which has maintenance window' do
      maintenance_window = create_change_window
      this_change = Account.current.itil_changes.find(@change_ids.first)
      this_change.change_window_id = maintenance_window.id
      this_change.save!

      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(search_response)))

      ics_export_params[:advanced_data_hash] = '{"all":[{"value":"six_months","condition":"created_at","operator":"is_greater_than"}]}'
      ics_export_params[:data_hash] = ''
      es_data = Change::CalendarExport::Ics.new(ics_export_params, @start_date, @end_date).fetch_es_items
      expect(es_data.size).to eq(@change_ids.size)
    end

    it 'should send no_export_data email if data is not present for the itil_changes' do
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(empty_search_response)))
      cal_exporter = Export::CalendarExporter.new(ics_export_params.merge(filter: ['itil_changes']))
      expect(DataExportMailer).to receive(:no_export_data)
      cal_exporter.export
    end

  end
end
