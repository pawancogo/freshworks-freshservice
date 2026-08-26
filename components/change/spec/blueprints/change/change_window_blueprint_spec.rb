# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Change::ChangeWindowBlueprint, type: :blueprint do
  include Change::ChangeWindowsTestHelper

  describe 'JSON render' do
    let(:change_window) { create_change_window(maintenance_window_params) }

    def maintenance_window_params(args = {})
      { type: :maintenance_window, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, last_updated_by: User.first.id, start_time: Time.zone.now.strftime('%d-%m-%Y,%I:%M %p'), end_time: (Time.zone.now + 15.minutes).strftime('%d-%m-%Y,%I:%M %p'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }), criteria: ({}) }), alert_suppression: true}
    end

    it 'should render skeleton view fields' do
      expected_keys = %w(id created_at updated_at)
      json = Change::ChangeWindowBlueprint.render_as_json(change_window, view: :skeleton)
      expect(json.keys).to match_array(expected_keys)
    end

    it 'should render private_api view fields' do
      expected_keys = %w(id name description locked start_time end_time created_at updated_at workspace_id alert_suppression)
      json = Change::ChangeWindowBlueprint.render_as_json(change_window, view: :private_api)
      expect(json.keys).to match_array(expected_keys)
    end

    it 'should render private_ember_maintenance_window view fields' do
      json = Change::ChangeWindowBlueprint.render_as_json(change_window, view: :private_ember_maintenance_window)
      expect(json.keys).to include('alert_suppression')
    end

    it 'should render central_heavy_fields view fields' do
      expected_keys = %w(name description)
      json = Change::ChangeWindowBlueprint.render_as_json(change_window, view: :central_heavy_fields)
      expect(json.keys).to match_array(expected_keys)
    end

    it 'should render central_associations view fields' do
      expected_keys = %w(event itil_changes)
      json = Change::ChangeWindowBlueprint.render_as_json(change_window, view: :central_associations)
      expect(json.keys).to match_array(expected_keys)
    end

    it 'should render marketplace_serverless_data view fields' do
      expected_keys = %w(id name description window_start_date window_end_date)
      json = Change::ChangeWindowBlueprint.render_as_json(change_window, view: :marketplace_serverless_data)
      expect(json.keys).to match_array(expected_keys)
    end

    context 'with esm' do
      before do
        @account.features.status_page.destroy
        reset_account_cache
      end
      it 'should render central_skeleton view with ws_id if esm enabled' do
        expected_keys = %w(id locked start_time end_time user_list workspace_id created_at updated_at alert_suppression)
        json = Change::ChangeWindowBlueprint.render_as_json(change_window, view: :central_skeleton)
        expect(json.keys).to match_array(expected_keys)
      end
    end

    context 'with status page feature' do
      before do
        Config.destroy_status_page!
        @account.features.status_page.create
        reset_account_cache
      end

      after do
        @account.features.status_page.destroy
        Config.destroy_status_page!
        reset_account_cache
      end

      it 'should render expected fields' do
        expected_keys = %w(id locked start_time end_time user_list created_at updated_at status_page_ref_id workspace_id alert_suppression)
        json = Change::ChangeWindowBlueprint.render_as_json(change_window, view: :central_skeleton)
        expect(json.keys).to match_array(expected_keys)
      end
    end

    context 'without status page feature' do
      before do
        @account.features.status_page.destroy
        @account.reload
        @account.reset_feature_from_cache_variable
      end

      it 'should render expected fields' do
        expected_keys = %w(id locked start_time end_time user_list created_at updated_at workspace_id alert_suppression)
        json = Change::ChangeWindowBlueprint.render_as_json(change_window, view: :central_skeleton)
        expect(json.keys).to match_array(expected_keys)
      end
    end
  end

  def reset_account_cache
    @account.reset_feature_from_cache_variable
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:features_list, @account.id))
    @account.reload
  end
end
