# frozen_string_literal: true
require_relative '../../spec_helper'
require(Rails.root.join('components/itil/spec/helpers/itil/pcr_advanced_export_helper.rb'))

RSpec.describe Change::ChangeEventHelper do
  include Itil::ChangeHelper
  include Change::ChangeWindowsTestHelper
  include WorkspaceTestHelper
  include Change::ChangeEventHelper
  include ::Itil::PcrAdvancedExportHelper

  before_all do
   @user = add_test_agent(Account.current)
 end

  describe 'change window filter' do

    before(:each) do
      allow_any_instance_of(Change::ChangeEventHelper).to receive(:action).and_return('generate_pdf')
    end

    describe 'esm' do

      before(:each) do
        Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @primary_ws.make_current
        @user.make_current
      end

      it 'should return windows esm' do
        stub_params(change_event_params({start_time: (Time.zone.now - 1.day).strftime('%Y-%m-%d %H:%M:%S'), datahash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }].to_json, filter:  'maintenance_window', workspace_id: @primary_ws.display_id}))
        @filter = ['maintenance_window']
        window = create_change_window({workspace_id: @primary_ws.display_id})
        result = change_window_filter
        expect(result[:maintenance_window][0][:id]).to eq(window.id)
        expect(result).to include(:maintenance_window, :blackout_window, :cab_meeting)
      end

      it 'should return windows when workspace id is not in params esm' do
        secondary_ws = Workspace.primary_workspace
        stub_params(change_event_params({start_time: (Time.zone.now - 1.day).strftime('%Y-%m-%d %H:%M:%S'), datahash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }].to_json, filter: 'maintenance_window'}))
        allow_any_instance_of(User).to receive(:user_workspaces_exclude_global).and_return([@primary_ws, secondary_ws])
        @filter = ['maintenance_window']
        window_primary = create_change_window({workspace_id: @primary_ws.display_id})
        window_secondary = create_change_window({workspace_id: secondary_ws.display_id})
        result = change_window_filter
        expect(result[:maintenance_window][0][:id]).to eq(window_primary.id)
        expect(result[:maintenance_window][1][:id]).to eq(window_secondary.id)
        expect(result).to include(:maintenance_window, :blackout_window, :cab_meeting)
      end

      it('will return change when filters_v2 is enabled') do
        stub_params(change_event_params({start_time: (Time.zone.now - 1.day).strftime('%Y-%m-%d %H:%M:%S'), filter:  'itil_changes', workspace_id: @primary_ws.id}))
        create_change_window({workspace_id: @primary_ws.display_id})
        @filter = ['itil_changes']
        stub_search_response('change', { arg: { planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 3.days)}})
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
        result = change_window_filter
        expect(result[:itil_changes].size).to eq(2)
      end

      it('will return change when filters_v2 is enabled with datahash') do
        stub_params(change_event_params({start_time: (Time.zone.now - 1.day).strftime('%Y-%m-%d %H:%M:%S'), datahash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }].to_json, filter:  'itil_changes', workspace_id: @primary_ws.id}))
        create_change_window({workspace_id: @primary_ws.display_id})
        @filter = ['itil_changes']
        stub_search_response('change', { arg: { planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 3.days)}})
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
        result = change_window_filter
        expect(result[:itil_changes].size).to eq(2)
      end

      it('will return change when filters_v2 is enabled with advanced_data_hash') do
        stub_params(change_event_params({start_time: (Time.zone.now - 1.day).strftime('%Y-%m-%d %H:%M:%S'), advanced_data_hash: { 'all' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }]}.to_json, filter:  'itil_changes', workspace_id: @primary_ws.id}))
        create_change_window({workspace_id: @primary_ws.display_id})
        @filter = ['itil_changes']
        stub_search_response('change', { arg: { planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 3.days)}})
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
        result = change_window_filter
        expect(result[:itil_changes].size).to eq(2)
      end

      it('will return change when filters_v2 is enabled with advanced_data_hash any filter') do
        stub_params(change_event_params({start_time: (Time.zone.now - 1.day).strftime('%Y-%m-%d %H:%M:%S'), advanced_data_hash: { 'any' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }]}.to_json, filter:  'itil_changes', workspace_id: @primary_ws.id}))
        create_change_window({workspace_id: @primary_ws.display_id})
        @filter = ['itil_changes']
        stub_search_response('change', { arg: { planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 3.days)}})
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
        result = change_window_filter
        expect(result[:itil_changes].size).to eq(2)
      end

      it('will return change when filters_v2 is enabled with total count above 100') do
        stub_params(change_event_params({start_time: (Time.zone.now - 1.day).strftime('%Y-%m-%d %H:%M:%S'), datahash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }].to_json, filter:  'itil_changes', workspace_id: @primary_ws.id}))
        create_change_window({workspace_id: @primary_ws.display_id})
        @filter = ['itil_changes']
        stub_search_response('change', { arg: { planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 3.days)}, count: 199 })
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
        result = change_window_filter
        expect(result[:itil_changes].size).to eq(4)
      end

      it('will return change when filters_v2 is enabled with total count above 1000') do
        stub_params(change_event_params({start_time: (Time.zone.now - 1.day).strftime('%Y-%m-%d %H:%M:%S'), datahash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }].to_json, filter:  'itil_changes', workspace_id: @primary_ws.id}))
        create_change_window({workspace_id: @primary_ws.display_id})
        @filter = ['itil_changes']
        stub_search_response('change', { arg: { planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 3.days)}, count: 1100 })
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
        result = change_window_filter
        expect(result[:itil_changes].size).to eq(20)
      end

      it('should return results with changes which has change maintenance window') do
        stub_params(change_event_params({start_time: (Time.zone.now - 1.day).strftime('%Y-%m-%d %H:%M:%S'), datahash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }].to_json, filter:  'itil_changes', workspace_id: @primary_ws.id}))
        stub_search_response('change', { arg: { planned_start_date: Time.zone.now, planned_end_date: (Time.zone.now + 3.days)}})
        @filter = ['itil_changes']
        maintenance_window = create_change_window({workspace_id: @primary_ws.display_id})
        last_change = Account.current.itil_changes.last
        last_change.change_window_id = maintenance_window.id
        last_change.save!
        allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID ]}})
        result = change_window_filter
        expect(result[:itil_changes].size).to eq(2)
      end

      it('should convert advanced data hash to system format') do
        stub_params(change_event_params({start_time: (Time.zone.now - 1.day).strftime('%Y-%m-%d %H:%M:%S'), advanced_data_hash: { 'any' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1', 'type' => 'default' }]}.to_json, filter:  'itil_changes', workspace_id: @primary_ws.id}))
        convert_filter_hash
        expect(JSON.parse(cname_params['advanced_data_hash'])['any'][0]['ff_name']).to eq('default')
      end
    end
  end

  describe 'validate and filter' do

    before(:each) do
      allow_any_instance_of(Change::ChangeEventHelper).to receive(:action).and_return('generate_pdf')
    end

    it 'should validate and filter params' do
      stub_params(change_event_params({datahash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }].to_json, filter:  'maintenance_window'}))
      expect(validate_filter_params).to eq(nil)
    end
    it 'should validate and filter params' do
      stub_params(change_event_params({filter: Faker::Lorem.characters(number: 5)}))
      expect(self).to receive(:render_request_error).with(:invalid_filter, 400)
      validate_filter_params
    end
    it 'should validate and filter params without datahash' do
      stub_params(change_event_params({filter: 'maintenance_window' }))
      expect(validate_filter_params).to eq(nil)
    end
    it 'should validate and filter params without filter' do
      stub_params(change_event_params({datahash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }].to_json}))
      expect(validate_filter_params).to eq(nil)
    end
    it 'should validate and filter params if all windows are present in params' do
      stub_params(change_event_params({datahash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => '1' }].to_json, filter: 'maintenance_window,blackout_window,itil_changes,cab_meeting'}))
      expect(validate_filter_params).to eq(nil)
    end
  end

  private

  def stub_params(params = {})
    allow_any_instance_of(Change::ChangeEventHelper).to receive(:params).and_return( ActiveSupport::HashWithIndifferentAccess.new(params))
  end

  def change_event_params( params = {})
    {start_date: params[:start_time] || Time.zone.now.strftime('%Y-%m-%d %H:%M:%S'),
       end_date: params[:end_time] || Time.zone.now.strftime('%Y-%m-%d %H:%M:%S'),
       user_ids: @user.id,
       scope: 'unresolved',
       data_hash: params[:datahash] ? params[:datahash] : nil,
       advanced_data_hash: params[:advanced_data_hash],
       filter:  params[:filter] || [], # params[:filter] || [],
       workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id }
  end
end
