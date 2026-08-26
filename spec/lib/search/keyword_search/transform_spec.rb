# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Search::KeywordSearch::Transform , type: :lib do
  describe '#custom_string_fields (via transform)' do
    let(:ws2_ticket_field) { double('TicketField', id: 100) }
    let(:ws3_ticket_field) { double('TicketField', id: 200) }

    let(:ws2_entry) do
      double('FlexifieldDefEntry',
        flexifield_name: 'ffs_01',
        flexifield_coltype: 'dropdown',
        ticket_field: ws2_ticket_field,
        nested_ticket_field: nil,
        workspace_id: 2
      )
    end

    let(:ws3_entry) do
      double('FlexifieldDefEntry',
        flexifield_name: 'ffs_01',
        flexifield_coltype: 'dropdown',
        ticket_field: ws3_ticket_field,
        nested_ticket_field: nil,
        workspace_id: 3
      )
    end

    let(:account) { Account.current }
    let(:all_entries_relation) { double('entries_relation') }
    let(:ws2_entries_relation) { double('ws2_entries_relation') }

    before do
      allow(account).to receive(:flexifield_def_entries).and_return(all_entries_relation)
      allow(all_entries_relation).to receive(:includes).with(:ticket_field, :nested_ticket_field).and_return(all_entries_relation)
      allow(all_entries_relation).to receive(:where).with(workspace_id: '2').and_return(ws2_entries_relation)
      allow(ws2_entries_relation).to receive(:includes).with(:ticket_field, :nested_ticket_field).and_return(ws2_entries_relation)
    end

    context 'when workspace_id is present in filter params' do
      before do
        allow(ws2_entries_relation).to receive(:each_with_object) do |arg, &block|
          result = arg
          block.call(ws2_entry, result)
          result
        end
      end

      it 'scopes flexifield entries to the specified workspace' do
        filter_hash = { 'workspace_id' => '2', 'ffs_01' => 'UK' }
        result = described_class.new(filter_hash).transform

        cf_str = result['filter_cf_str']
        expect(cf_str).to be_present
        expect(cf_str.first[:cf_val]).to include('100')
        expect(cf_str.first[:cf_val]).not_to include('200')
      end
    end

    context 'when workspace_id is absent (global search)' do
      before do
        allow(all_entries_relation).to receive(:each_with_object) do |arg, &block|
          result = arg
          block.call(ws2_entry, result)
          block.call(ws3_entry, result)
          result
        end
      end

      it 'falls back to account-level entries' do
        filter_hash = { 'ffs_01' => 'UK' }
        result = described_class.new(filter_hash).transform

        cf_str = result['filter_cf_str']
        expect(cf_str).to be_present
      end
    end

    context 'when workspace_id is global workspace' do
      before do
        allow(all_entries_relation).to receive(:each_with_object) do |arg, &block|
          result = arg
          block.call(ws2_entry, result)
          block.call(ws3_entry, result)
          result
        end
      end

      it 'uses account-level entries without workspace filter' do
        filter_hash = { 'workspace_id' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s, 'ffs_01' => 'UK' }
        result = described_class.new(filter_hash).transform

        cf_str = result['filter_cf_str']
        expect(cf_str).to be_present
      end
    end
  end

  describe '#transform' do
    context 'custom date range via created_at' do
      it 'uses end_of_day for the upper bound' do
        Time.use_zone('UTC') do
          filter_hash = { 'created_at' => 'Jun 01, 2025-Jun 30, 2025' }
          result = described_class.new(filter_hash).transform

          parsed_start = Time.zone.parse(result['filter_created_at_start'])
          parsed_end   = Time.zone.parse(result['filter_created_at_end'])

          expect(parsed_start).to eq(Time.zone.parse('Jun 01, 2025').beginning_of_day)
          expect(parsed_end).to eq(Time.zone.parse('Jun 30, 2025').end_of_day.change(usec: 0))
        end
      end
    end

    context 'preset date values' do
      it 'returns end_of_day for today' do
        Time.use_zone('UTC') do
          filter_hash = { 'created_at' => 'today' }
          result = described_class.new(filter_hash).transform

          parsed_end = Time.zone.parse(result['filter_created_at_end'])
          expect(parsed_end).to eq(Time.zone.now.end_of_day.change(usec: 0))
        end
      end

      it 'returns end_of_day for yesterday' do
        Time.use_zone('UTC') do
          filter_hash = { 'created_at' => 'yesterday' }
          result = described_class.new(filter_hash).transform

          parsed_end = Time.zone.parse(result['filter_created_at_end'])
          expect(parsed_end).to eq(Time.zone.now.yesterday.end_of_day.change(usec: 0))
        end
      end
    end
  end
end
