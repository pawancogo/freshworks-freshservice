# frozen_string_literal: true

require_relative '../../spec_helper'
# require_relative '../../../change/spec/helpers/change/change_window_test_helper'

describe ::Ams::AlertSuppressedItilChangesService, type: :helper do
  include Cmdb::CmdbTestHelper
  include(::Itil::ChangeHelper)

  let(:primary_ws) { Workspace.primary_workspace }
  let(:services) { create_config_item_list(2, { workspace_id: primary_ws.display_id, ci_type_id: Cmdb::CiType.services.id }) }
  let(:test_asset) { services.first }
  let(:test_change) { create_change }
  let(:input_payload) { { asset_ids: services.pluck(:display_id), alert_occurrence_time: Time.now.utc } }

  before do
    @account.make_current
    @account.reload
    services
  end

  it 'returns empty array without alert_occurrence_time in input' do
    input_payload.delete(:alert_occurrence_time)
    result = described_class.new(input_payload).call
    expect(result).to be_empty
  end

  it 'returns empty array without valid asset_ids in input' do
    input_payload[:asset_ids] = [Faker::Number.number]
    result = described_class.new(input_payload).call
    expect(result).to be_empty
  end

  it 'returns empty array without any valid itil_changes associated with assets' do
    result = described_class.new(input_payload).call
    expect(result).to be_empty
  end

  context 'with valid itil_changes associated with asset' do
    before do
      create_cmdb_request(item: test_asset, requestable: test_change)
    end

    context 'without any maintenance_window associated with change' do
      it 'returns empty array' do
        expect(test_asset.itil_changes).to be_present
        result = described_class.new(input_payload).call
        expect(result).to be_empty
      end
    end

    context 'with valid maintenance_window associated with change (associated with asset)' do
      let(:asset_obj) { create_config_item({ workspace_id: primary_ws.display_id, ci_type_id: Cmdb::CiType.services.id })  }
      let(:maintenance_window) { create_change_window({ type: :maintenance_window }) }
      let(:change_obj) { create_change({ change_window_id: maintenance_window.id }) }

      before do
        create_cmdb_request(item: asset_obj, requestable: change_obj)
      end

      context 'when maintenance_window alert_suppression setting disabled' do
        it 'returns itil_changes' do
          expect(asset_obj.itil_changes.last.change_window.alert_suppression?).to be_falsey
          result = described_class.new(input_payload).call
          expect(result).to be_empty
        end
      end

      context 'when maintenance_window has alert_suppression setting enabled' do
        before do
          maintenance_window.meta_info = { alert_suppression: true }
          maintenance_window.save!
        end

        it 'returns itil_changes, when can_suppress_alert? returns true' do
          allow_any_instance_of(described_class).to receive(:can_suppress_alert?).and_return(true)
          expect(asset_obj.itil_changes.last.change_window.alert_suppression?).to be_truthy
          result = described_class.new(input_payload).call
          expect(result).to all(be_a(Itil::Change))
        end

        it 'returns empty array, when can_suppress_alert? returns false' do
          allow_any_instance_of(described_class).to receive(:can_suppress_alert?).and_return(false)
          expect(asset_obj.itil_changes.last.change_window.alert_suppression?).to be_truthy
          result = described_class.new(input_payload).call
          expect(result).to be_empty
        end
      end
    end

    # combination of cases
    context '#can_suppress_alert?' do
      let(:asset_obj) { create_config_item({ workspace_id: primary_ws.display_id, ci_type_id: Cmdb::CiType.services.id }) }
      let(:mw_obj) { create_change_window({ type: :maintenance_window }) }
      let(:mw_start_date) { Time.zone.parse('2024-09-01 08:00:00') }
      let(:mw_end_date) { Time.zone.parse('2024-09-01 16:00:00') }
      let(:alert_occurrence_time) { Time.zone.parse('2024-09-01 12:00:00') }

      let(:mw_obj_updated) do
        mw_obj.start_time = mw_start_date
        mw_obj.end_time = mw_end_date
        mw_obj.save!
        mw_obj
      end

      let(:service_obj) { described_class.new(input_payload) }

      shared_examples 'suppress_alert' do
        it 'suppresses alert' do
          expect(service_obj.send(:can_suppress_alert?, alert_occurrence_time, mw_obj_updated)).to be true
        end
      end

      shared_examples 'do_not_suppress_alert' do
        it 'does not suppress alert' do
          expect(service_obj.send(:can_suppress_alert?, alert_occurrence_time, mw_obj_updated)).to be false
        end
      end

      # Case 1: when alert_occurrence_time is within maintenance window start time and end time
      context 'when alert_occurrence_time is within maintenance window start time and end time' do
        include_examples 'suppress_alert'
      end

      # Case 2: when alert_occurrence_time is not within maintenance window start time and end time
      context 'when alert_occurrence_time is not within maintenance window start time and end time' do
        let(:alert_occurrence_time) { Time.zone.parse('2024-09-01 17:00:00') }
        include_examples 'do_not_suppress_alert'
      end

      # Case 3: when maintenance window start time is greater than end time
      context 'when maintenance window start time is greater than end time' do
        let(:mw_start_date) { Time.zone.parse('2024-09-01 17:00:00') }
        let(:mw_end_date) { Time.zone.parse('2024-09-01 16:00:00') }
        include_examples 'do_not_suppress_alert'
      end

      # Case 4: when maintenance window end time is less than start time
      context 'when maintenance window end time is less than start time' do
        let(:mw_start_date) { Time.zone.parse('2024-09-01 08:00:00') }
        let(:mw_end_date) { Time.zone.parse('2024-09-01 07:30:00') }
        include_examples 'do_not_suppress_alert'
      end
    end
  end

  def create_change_window(params = {})
    change_event = create_change_event(params)
    change_window = FactoryBot.build(:itil_change_window,
                                      name: Faker::Lorem.words(number: 10).join(' '),
                                      description: Faker::Lorem.paragraph,
                                      start_time:  params[:start_time] || Time.now.utc.strftime('%d-%m-%Y,%I:%M %p'),
                                      end_time:  params[:end_time] || (Time.now.utc + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'),
                                      account_id: @account.id,
                                      change_event_id: params[:change_event_id] || change_event.id,
                                      last_updated_by: params[:last_updated_by] || @account.users.first.id,
                                      user_list: params[:user_list] || nil,
                                      workspace_id: params[:workspace_id] || nil,
                                      status_page_ref_id: params[:status_page_ref_id] || nil,
                                      alert_suppression: params[:alert_suppression] || nil

    )
    change_window.save
    change_window
  end

  def create_change_event(params = {})
    change_event = FactoryBot.build(:itil_change_event,
                                     account_id: @account.id,
                                     event_type: Itil::ChangeEvent::EVENT_TYPES[params[:type]] || Itil::ChangeEvent::EVENT_TYPES[:maintenance_window],
                                     additional_info: params[:additional_info] || nil,
                                     reminder_info: params[:reminder_info] || {meeting_reminder:{ subject: Faker::Lorem.sentence(word_count: 4), description: Faker::Lorem.paragraph }},
                                     criteria: params[:change_event ] ? params[:change_event ][:criteria] : nil

    )
    change_event.save
    change_event
  end
end
