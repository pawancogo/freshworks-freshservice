# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Change::ChangeWindows::ImpactedServicesFetcher, type: :service do
  include Change::ChangeWindowsTestHelper
  include Itil::ChangeHelper
  include Cmdb::CmdbTestHelper

  describe '#call' do
    let(:maintenance_window_params) do
      { type: :maintenance_window, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: (Time.zone.now - 2.days).strftime('%Y-%m-%d %H:%M:%S'), end_time: (Time.zone.now + 2.days).strftime('%Y-%m-%d %H:%M:%S'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }), criteria: nil}) }
    end
    let(:maintenance_window) { create_change_window(maintenance_window_params) }

    it 'does nothing when change window is not present' do
      expect(described_class.call(change_window: nil)).to be_nil
    end

    it 'returns empty array when no changes are associated with the window' do
      expect(described_class.call(change_window: maintenance_window)).to be_blank
    end

    it 'returns empty array when the change has no impacted services' do
      create_change({ change_window_id: maintenance_window.id })
      expect(described_class.call(change_window: maintenance_window)).to be_blank
    end

    context 'when an associated change has impacted services' do
      let(:config_item) { create_config_item({ ci_type_id: @account.ci_types.services.id }) }

      before do
        change = create_change({ change_window_id: maintenance_window.id })
        create_cmdb_request(item: config_item, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])
      end

      it 'returns impacted services' do
        result = described_class.call(change_window: maintenance_window)
        expect(result.size).to eq(1)
        expect(result.first.id).to eq(config_item.id)
      end
    end

    context 'when multiple changes have no impacted services' do
      before do
        3.times { create_change({ change_window_id: maintenance_window.id }) }
      end

      it 'returns empty array' do
        expect(described_class.call(change_window: maintenance_window)).to be_blank
      end
    end

    context 'when the changes have unique impacted services' do
      before do
        3.times do
          change = create_change({ change_window_id: maintenance_window.id })
          config_item = create_config_item({ ci_type_id: @account.ci_types.services.id })
          create_cmdb_request(item: config_item, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])
        end
      end

      it 'returns impacted services' do
        result = described_class.call(change_window: maintenance_window)
        expect(result.size).to eq(3)
      end
    end

    context 'when the changes have common impacted services' do
      let(:config_item) { create_config_item({ ci_type_id: @account.ci_types.services.id }) }

      before do
        3.times do
          change = create_change({ change_window_id: maintenance_window.id })
          create_cmdb_request(item: config_item, requestable: change, item_type: Cmdb::Request::ITEM_TYPE[:cmdb_service])
        end
      end

      it 'returns impacted services' do
        result = described_class.call(change_window: maintenance_window)
        expect(result.size).to eq(1)
        expect(result.first.id).to eq(config_item.id)
      end
    end
  end
end
