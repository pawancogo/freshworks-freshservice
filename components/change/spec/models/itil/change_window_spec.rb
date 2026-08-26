# frozen_string_literal: true

require_relative '../../spec_helper'
require Rails.root.join('spec/lib/data_version/model_spec.rb')

RSpec.describe Itil::ChangeWindow do
  include Change::ChangeWindowsTestHelper

  context 'Maintenance Window central push cases' do
    let(:change_window) { create_change_window(maintenance_window_params) }

    it 'should push to central when change window is created' do
      count = FreshPipe.jobs.count
      create_change_window(maintenance_window_params)
      expect(FreshPipe.jobs.count == count + 1)
    end

    it 'should push to central when change window is updated' do
      count = FreshPipe.jobs.count
      change_window.update(name: "updated")
      expect(FreshPipe.jobs.count == count + 1)
    end

    it 'should push to central when change window is deleted' do
      count = FreshPipe.jobs.count
      change_window.destroy
      expect(FreshPipe.jobs.count == count + 1)
    end
  end

  context 'Blackout Window central push cases' do
    let(:change_window) { create_change_window(blackout_window_params) }

    it 'should push to central when change window is created' do
      count = FreshPipe.jobs.count
      create_change_window(blackout_window_params)
      expect(FreshPipe.jobs.count == count + 1)
    end

    it 'should push to central when change window is updated' do
      count = FreshPipe.jobs.count
      change_window.update(name: "updated")
      expect(FreshPipe.jobs.count == count + 1)
    end

    it 'should push to central when change window is deleted' do
      count = FreshPipe.jobs.count
      change_window.destroy
      expect(FreshPipe.jobs.count == count + 1)
    end
  end

  context 'Blackout window validations' do

    def create_and_validate_change(planned_start_date:, planned_end_date:, expected_window_id: nil)
      change = current_account.itil_changes.new(FactoryBot.attributes_for(:itil_change))
      change.planned_start_date = planned_start_date
      change.planned_end_date = planned_end_date
      window = change.blackout_window
      if expected_window_id
        expect(window.id).to eq(expected_window_id)
      else
        expect(window).to be_nil
      end
    end

    it 'when the time range completely overlaps with the window' do
      change_window = create_change_window(blackout_window_params)
      create_and_validate_change(
        planned_start_date: Time.zone.now + 2.minutes,
        planned_end_date: Time.zone.now + 7.minutes,
        expected_window_id: change_window.id
      )
    end

    it 'when the time range does not overlap with the window' do
      create_change_window(blackout_window_params)
      create_and_validate_change(
        planned_start_date: Time.zone.now - 60.minutes,
        planned_end_date: Time.zone.now - 10.minutes
      )
    end

    it 'when the planned_start_date range overlaps with the window' do
      change_window = create_change_window(blackout_window_params)
      create_and_validate_change(
        planned_start_date: Time.zone.now + 2.minutes,
        planned_end_date: Time.zone.now + 62.minutes,
        expected_window_id: change_window.id
      )
    end

    it 'when the planned_end_date range overlaps with the window' do
      change_window = create_change_window(blackout_window_params)
      create_and_validate_change(
        planned_start_date: Time.zone.now - 10.minutes,
        planned_end_date: Time.zone.now + 10.minutes,
        expected_window_id: change_window.id
      )
    end

    it 'FS-180881 - when the blackout window is inside the change' do
      change_window = create_change_window(blackout_window_params)
      create_and_validate_change(
        planned_start_date: Time.zone.now - 10.minutes,
        planned_end_date: Time.zone.now + 50.minutes,
        expected_window_id: change_window.id
      )
    end

    it 'when there is no change_window' do
      create_and_validate_change(
        planned_start_date: Time.zone.now + 2.minutes,
        planned_end_date: Time.zone.now + 7.minutes
      )
    end
  end

  context 'Cab Meetings central push cases' do
    let(:change_window) { create_change_window(cab_meeting_params) }

    def cab_meeting_params
      { type: :cab_meeting, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, last_updated_by: @agent.id, start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }), criteria: ({}) }) }
    end

    it 'should push to central when change window is created' do
      count = FreshPipe.jobs.count
      create_change_window(cab_meeting_params)
      expect(FreshPipe.jobs.count == count + 1)
    end

    it 'should push to central when change window is updated' do
      count = FreshPipe.jobs.count
      change_window.update(name: "updated")
      expect(FreshPipe.jobs.count == count + 1)
    end

    it 'should push to central when change window is deleted' do
      count = FreshPipe.jobs.count
      change_window.destroy
      expect(FreshPipe.jobs.count == count + 1)
    end
  end

  context 'Update association ES' do
    it 'should enqueue bulk search reindex job for change association when there is update in name' do
      change_window = create_change_window(maintenance_window_params)
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        change_window.update(name: Faker::Lorem.words(number: 2).join(' '))
        es_bulk_jobs = Sidekiq::Worker.jobs.select { |job| job['queue'] == 'es_bulk_index' && job['args'][0].dig('attribute') == 'change_window' }
        expect(es_bulk_jobs.size).to be_eql(1)
      end
    end
  end

  context 'Central job args' do
    let(:change_window) { create_change_window(maintenance_window_params) }
    let(:central_skeleton_keys) { Change::ChangeWindowBlueprint.render_as_hash(change_window, { view: :central_skeleton, root: 'change_window'})['change_window'].keys }

    it 'receives expected args when a change window is created' do
      Sidekiq::Testing.fake! do
        change_window = create_change_window(maintenance_window_params)
        job = Sidekiq::Worker.jobs.select { |job| job['args'][0].dig('params', 'payload_type') == 'change_window_create' }.first
        params = job['args'][0]['params']
        central_properties_received = params["central_properties"].keys.map(&:to_sym)
        expect(central_properties_received).to match_array(central_skeleton_keys)
        expect(params['central_changes']['model_changes']['id'][1]).to be_eql(change_window.id)
        expect(params['central_changes']['model_changes']['name'][1]).to be_eql(change_window.name)
        expect(params['central_changes']['model_changes']['description'][1]).to be_eql(change_window.description)
        expect(params['central_changes']['model_changes']['change_event_id'][1]).to be_eql(change_window.change_event_id)
        expect(params['central_changes']['model_changes']['meta_info'][1]['alert_suppression']).to be_eql(change_window.alert_suppression)
      end
    end

    it 'receives expected args when a change window is updated' do
        updated_name = Faker::Lorem.words(number: 2).join(' ')
        Sidekiq::Testing.fake! do
        change_window.update(name: updated_name)
        job = Sidekiq::Worker.jobs.select { |job| job['args'][0].dig('params', 'payload_type') == 'change_window_update' }.first
        params = job['args'][0]['params']
        central_properties_received = params["central_properties"].keys.map(&:to_sym)
        expect(central_properties_received).to match_array(central_skeleton_keys)
        expect(params['central_changes']['model_changes']['id'][1]).to be_eql(change_window.id)
        expect(params['central_changes']['model_changes']['name'][1]).to be_eql(updated_name)
        expect(params['central_changes']['model_changes']['description'][1]).to be_eql(change_window.description)
        expect(params['central_changes']['model_changes']['change_event_id'][1]).to be_eql(change_window.change_event_id)
        expect(params['central_changes']['model_changes']['meta_info'][1]['alert_suppression']).to be_eql(change_window.alert_suppression)
      end
    end

    it 'receives expected args when a change window is deleted' do
      Sidekiq::Testing.fake! do
        change_window.destroy
        job = Sidekiq::Worker.jobs.select { |job| job['args'][0].dig('params', 'payload_type') == 'change_window_destroy' }.first
        params = job['args'][0]['params']
        central_properties_received = params["central_properties"].keys.map(&:to_sym)
        expect(central_properties_received).to match_array(central_skeleton_keys)
        expect(params['central_properties']['id']).to be_eql(change_window.id)
        expect(params['central_properties']['alert_suppression']).to be_eql(change_window.alert_suppression)
      end
    end
  end

  context '#alert_suppression?' do
    context 'when meta_info has alert_suppression set to true' do
      let(:change_window) { create_change_window(maintenance_window_params) }

      it 'returns true for a persisted record' do
        expect(change_window.alert_suppression?).to be_truthy
      end

      it 'returns true when called on a destroyed (frozen) record and does not raise an error' do
        change_window.destroy
        expect(change_window.frozen?).to be true
        expect(change_window.alert_suppression?).to be_truthy
      end
    end

    context 'when meta_info has alert_suppression set to false' do
      let(:change_window) do
        create_change_window(
          type: :maintenance_window,
          name: Faker::Lorem.words(number: 10).join(' '),
          description: Faker::Lorem.paragraph,
          last_updated_by: User.first.id,
          start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'),
          end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'),
          change_event: { additional_info: { repeat_info: { interval: '1', frequency: 'daily', occurrence_count: 1 } }, criteria: {} },
          alert_suppression: false
        )
      end

      it 'returns false for a persisted record' do
        expect(change_window.alert_suppression?).to be_falsey
      end

      it 'returns false when called on a destroyed (frozen) record and does not raise an error' do
        change_window.destroy
        expect(change_window.frozen?).to be true
        expect(change_window.alert_suppression?).to be_falsey
      end
    end

    context 'when meta_info is nil' do
      let(:change_window) do
        window = create_change_window(
          type: :maintenance_window,
          name: Faker::Lorem.words(number: 10).join(' '),
          description: Faker::Lorem.paragraph,
          last_updated_by: User.first.id,
          start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'),
          end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'),
          change_event: { additional_info: { repeat_info: { interval: '1', frequency: 'daily', occurrence_count: 1 } }, criteria: {} }
        )
        window.update_column(:meta_info, nil)
        window.reload
      end

      it 'returns false for a persisted record' do
        expect(change_window.meta_info).to be_nil
        expect(change_window.alert_suppression?).to be_falsey
      end

      it 'returns false when called on a destroyed (frozen) record and does not raise an error' do
        change_window.destroy
        expect(change_window.frozen?).to be true
        expect(change_window.alert_suppression?).to be_falsey
      end
    end

    context 'when meta_info is set but does not have alert_suppression key' do
      let(:change_window) do
        window = create_change_window(maintenance_window_params)
        window.update_column(:meta_info, { 'other_key' => 'value' })
        window.reload
      end

      it 'returns false for a persisted record' do
        expect(change_window.meta_info).to be_present
        expect(change_window.meta_info['alert_suppression']).to be_nil
        expect(change_window.alert_suppression?).to be_falsey
      end

      it 'returns false when called on a destroyed (frozen) record and does not raise an error' do
        change_window.destroy
        expect(change_window.frozen?).to be true
        expect(change_window.alert_suppression?).to be_falsey
      end
    end
  end

  def maintenance_window_params(args = {})
    { type: :maintenance_window, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, last_updated_by: User.first.id, start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }), criteria: ({}) }), alert_suppression: true}
  end

  let(:blackout_window_params) do
    {
      type: :blackout_window,
      workspace_id: @primary_workspace.id,
      name: Faker::Lorem.words(number: 10).join(' '),
      description: Faker::Lorem.paragraph,
      last_updated_by: @agent.id,
      start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'),
      end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'),
      change_event: {
        additional_info: {
          repeat_info: {
            interval: '1',
            frequency: 'daily',
            occurrence_count: 1
          }
        },
        criteria: {}
      }
    }
  end
end
