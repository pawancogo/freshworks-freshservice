# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Change::ChangeWindowHelper do
  include Change::ChangeWindowHelper
  include Itil::ChangeHelper
  include Change::ChangeWindowsTestHelper
  include WorkspaceTestHelper

  def maintenance_window_params(criteria = nil)
    { type: :maintenance_window, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: (Time.zone.now - 2.days).strftime('%Y-%m-%d %H:%M:%S'), end_time: (Time.zone.now + 2.days).strftime('%Y-%m-%d %H:%M:%S'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }), criteria: criteria.presence}) }
  end

  def overlapping_window_params(criteria = nil)
    { type: :maintenance_events, start_time: (Time.zone.now ).strftime('%Y-%m-%d %H:%M:%S'), end_time: (Time.zone.now).strftime('%Y-%m-%d %H:%M:%S'), change_window: ({ criteria: criteria.presence} ) } # can we use criteria.presence instead of criteria ? [criteria] : nil
  end

  before(:each) do
    user = add_test_agent(Account.current)
    @user = user.make_current
    Account.current.change_windows.destroy_all
    Account.current.change_events.destroy_all
  end

  it 'should check overlap events and return false if there is no match' do
    overlapp_window_params = overlapping_window_params
    overlap_presence = check_overlap_events(overlapp_window_params[:start_time], overlapp_window_params[:end_time], overlapp_window_params[:change_window][:criteria], overlapp_window_params[:type])
    expect(overlap_presence).to eq(false)
  end

  it 'should check overlap events and return true if there is no criteria' do
    params = {type: 'maintenance_events'}
    allow_any_instance_of(Change::ChangeWindowHelper).to receive(:params).and_return(params)
    create_change_window(maintenance_window_params)
    overlapp_window_params = overlapping_window_params
    overlap_presence = check_overlap_events(overlapp_window_params[:start_time], overlapp_window_params[:end_time], overlapp_window_params[:change_window][:criteria], overlapp_window_params[:type])
    expect(overlap_presence).to eq(true)
  end

  it 'should check overlap events and return false if criteria is not present in params' do
    params = {type: 'maintenance_events'}
    allow_any_instance_of(Change::ChangeWindowHelper).to receive(:params).and_return(params)
    create_change_window(maintenance_window_params([({'name' => 'status', 'operator' => 'is', 'value' => '1'})]))
    overlapp_window_params = overlapping_window_params
    overlap_presence = check_overlap_events(overlapp_window_params[:start_time], overlapp_window_params[:end_time], overlapp_window_params[:change_window][:criteria], overlapp_window_params[:type])
    expect(overlap_presence).to eq(false)
  end

  it 'should check overlap events and return true if there is match in criteria' do
    params = {type: 'maintenance_events'}
    allow_any_instance_of(Change::ChangeWindowHelper).to receive(:params).and_return(params)
    create_change_window(maintenance_window_params([({'name' => 'status', 'operator' => 'is', 'value' => '1'})]))
    overlapp_window_params = overlapping_window_params([({'name' => 'status', 'operator' => 'is', 'value' => '1'})])
    overlap_presence = check_overlap_events(overlapp_window_params[:start_time], overlapp_window_params[:end_time], overlapp_window_params[:change_window][:criteria], overlapp_window_params[:type])
    expect(overlap_presence).to eq(true)
  end

  it 'should check overlap events and return false if value in criteria does not match' do
    params = {type: 'maintenance_events'}
    allow_any_instance_of(Change::ChangeWindowHelper).to receive(:params).and_return(params)
    create_change_window(maintenance_window_params([({'name' => 'status', 'operator' => 'is', 'value' => '1'})]))
    overlapp_window_params = overlapping_window_params([({'name' => 'status', 'operator' => 'is', 'value' => '2'})])
    overlap_presence = check_overlap_events(overlapp_window_params[:start_time], overlapp_window_params[:end_time], overlapp_window_params[:change_window][:criteria], overlapp_window_params[:type])
    expect(overlap_presence).to eq(false)
  end

  it 'should check overlap events and return false if there is no match in criteria' do
    params = {type: 'maintenance_events'}
    allow_any_instance_of(Change::ChangeWindowHelper).to receive(:params).and_return(params)
    create_change_window(maintenance_window_params([({'name' => 'priority', 'operator' => 'is', 'value' => '1'})]))
    overlapp_window_params = overlapping_window_params([({'name' => 'status', 'operator' => 'is', 'value' => '1'})])
    overlap_presence = check_overlap_events(overlapp_window_params[:start_time], overlapp_window_params[:end_time], overlapp_window_params[:change_window][:criteria], overlapp_window_params[:type])
    expect(overlap_presence).to eq(false)
  end

  it 'should check overlap events and return false if there operator different' do
    params = {type: 'maintenance_events'}
    allow_any_instance_of(Change::ChangeWindowHelper).to receive(:params).and_return(params)
    create_change_window(maintenance_window_params([({'name' => 'priority', 'operator' => 'is', 'value' => '1'})]))
    overlapp_window_params = overlapping_window_params([({'name' => 'priority', 'operator' => 'is_not', 'value' => '1'})])
    overlap_presence = check_overlap_events(overlapp_window_params[:start_time], overlapp_window_params[:end_time], overlapp_window_params[:change_window][:criteria], overlapp_window_params[:type])
    expect(overlap_presence).to eq(false)
  end

  it 'should check overlap events and return true if there is no  criteria' do # can we mention for blackout window here?
    params = {type: 'blackout_events'}
    allow_any_instance_of(Change::ChangeWindowHelper).to receive(:params).and_return(params)
    create_change_window({ type: :blackout_windows, name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph, start_time: (Time.zone.now + 1.day).strftime('%Y-%m-%d %H:%M:%S'), end_time: (Time.zone.now + 2.days).strftime('%Y-%m-%d %H:%M:%S'), change_event: ({ additional_info: ({ repeat_info: ({ interval: '1', frequency: 'daily', occurrence_count: 1 }) }), criteria: nil}) })
    overlapp_window_params = { type: :maintenance_events, start_time: (Time.zone.now ).strftime('%Y-%m-%d %H:%M:%S'), end_time: (Time.zone.now).strftime('%Y-%m-%d %H:%M:%S'), change_window: ({ criteria: nil} ) }
    overlap_presence = check_overlap_events(overlapp_window_params[:start_time], overlapp_window_params[:end_time], overlapp_window_params[:change_window][:criteria], overlapp_window_params[:type])
    expect(overlap_presence).to eq(false)
  end

  describe 'esm' do
    before(:each) do
      params = {type: 'maintenance_events'}
      allow_any_instance_of(Change::ChangeWindowHelper).to receive(:params).and_return(params)
      create_change_window(maintenance_window_params)
      Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      primary_ws = Workspace.primary_workspace
      primary_ws.make_current
      params = maintenance_window_params
      create_change_window(params[:workspace_id] => primary_ws.display_id)
    end
    it 'should check overlap events and return true if there is match esm' do
      overlapp_window_params = overlapping_window_params
      overlap_presence = check_overlap_events(overlapp_window_params[:start_time], overlapp_window_params[:end_time], overlapp_window_params[:change_window][:criteria], overlapp_window_params[:type])
      expect(overlap_presence).to eq(true)
    end
    it 'should check overlap events and return false if there is no match esm' do
      overlapp_window_params = overlapping_window_params([({'name' => 'priority', 'operator' => 'is_not', 'value' => '1'})])
      overlap_presence = check_overlap_events(overlapp_window_params[:start_time], overlapp_window_params[:end_time], overlapp_window_params[:change_window][:criteria], overlapp_window_params[:type])
      expect(overlap_presence).to eq(false)
    end
  end
end
