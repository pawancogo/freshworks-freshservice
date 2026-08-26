# frozen_string_literal: true

require 'spec_helper'
require './spec/lib/activities_log/transformers/ticket_activities_helper.rb'

describe ActivitiesLog::Transformers::TicketTransformer, 'checklist_update activities', type: :unit do
  include ActivitiesLog::Transformers::TicketActivitiesHelper
  include TicketHelper
  include WorkspaceHelper
  include Catalog::ItemHelper
  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'checklist_update activities' do
    let(:test_instance) { ActivitiesLog::Transformers::TicketTransformer.new }
    let(:actor) { { id: @agent.id, name: @agent.name, type: 0 } }
    let(:timestamp) { Time.current.to_i * 1000 }

    def construct_checklist_activity_response(checklist_items, service_item_name = 'Test Service Item')
      JSON.parse({
        "links": [],
        "data": [
          {
            "actor": actor,
            "timestamp": timestamp,
            "object": {
              "type": 'ticket',
              "id": 1
            },
            "account_id": '1',
            "content": {
              "actor_name": actor[:name],
              "associations": {
                "checklistable": {
                  "item": {
                    "name": service_item_name
                  }
                }
              },
              "changes": {
                "items": checklist_items
              }
            },
            "action": 'checklist_update'
          }
        ]
      }.to_json)
    end

    describe '#transform when action is checklist_update' do
      it 'processes checklist_update action' do
        checklist_items = [
          { title: 'Item 1', checked: [false, true] },
          { title: 'Item 2', checked: [true, false] }
        ]
        response = construct_checklist_activity_response(checklist_items)
        test_instance.instance_variable_set(:@response, response)
        test_instance.instance_variable_set(:@params_obj, {})
        result = test_instance.transform

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result[0][:actor][:id]).to eq(actor[:id].to_i)
        expect(result[0][:actor][:name]).to eq(actor[:name])
        expect(result[0][:content]).to be_present
        expect(result[0][:timestamp]).to be_a(Time)
      end

      it 'skips checklist_update when checklist_activity_transformer returns blank' do
        response = construct_checklist_activity_response([], nil)
        test_instance.instance_variable_set(:@response, response)
        test_instance.instance_variable_set(:@params_obj, {})
        result = test_instance.transform

        expect(result).to be_an(Array)
        expect(result).to be_empty
      end
    end

    describe '#process_checklist_activities' do
      it 'processes checklist activities and appends to parsed_activities' do
        checklist_items = [
          { title: 'Item 1', checked: [false, true] }
        ]
        activity = {
          actor: actor,
          timestamp: timestamp,
          content: {
            associations: {
              checklistable: {
                item: { name: 'Test Service Item' }
              }
            },
            changes: {
              items: checklist_items
            }
          }
        }.with_indifferent_access

        parsed_activities = []
        test_instance.send(:process_checklist_activities, activity, parsed_activities)

        expect(parsed_activities.length).to eq(1)
        expect(parsed_activities[0][:actor][:id]).to eq(actor[:id].to_i)
        expect(parsed_activities[0][:content]).to be_present
        expect(parsed_activities[0][:timestamp]).to be_a(Time)
      end

      it 'returns early when checklist_activity_transformer returns blank' do
        activity = {
          actor: actor,
          timestamp: timestamp,
          content: {
            associations: {
              checklistable: {
                item: { name: nil }
              }
            },
            changes: {
              items: []
            }
          }
        }.with_indifferent_access

        parsed_activities = []
        test_instance.send(:process_checklist_activities, activity, parsed_activities)

        expect(parsed_activities).to be_empty
      end

      it 'skips activities with blank content' do
        checklist_items = [
          { title: nil, checked: [false, true] }
        ]
        activity = {
          actor: actor,
          timestamp: timestamp,
          content: {
            associations: {
              checklistable: {
                item: { name: 'Test Service Item' }
              }
            },
            changes: {
              items: checklist_items
            }
          }
        }.with_indifferent_access

        parsed_activities = []
        test_instance.send(:process_checklist_activities, activity, parsed_activities)

        expect(parsed_activities).to be_empty
      end
    end

    describe '#checklist_activity_transformer' do
      it 'returns array of activities when service_item_name is present' do
        activity = {
          actor: actor,
          content: {
            associations: {
              checklistable: {
                item: { name: 'Test Service Item' }
              }
            },
            changes: {
              items: [
                { title: 'Item 1', checked: [false, true] }
              ]
            }
          }
        }.with_indifferent_access

        result = test_instance.send(:checklist_activity_transformer, activity)
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
      end

      it 'returns empty array when service_item_name is blank' do
        activity = {
          content: {
            associations: {
              checklistable: {
                item: { name: nil }
              }
            },
            changes: {
              items: [
                { title: 'Item 1', checked: [false, true] }
              ]
            }
          }
        }.with_indifferent_access

        result = test_instance.send(:checklist_activity_transformer, activity)
        expect(result).to eq([])
      end

      it 'returns empty array when service_item is missing' do
        activity = {
          content: {
            associations: {
              checklistable: {}
            },
            changes: {
              items: []
            }
          }
        }.with_indifferent_access

        result = test_instance.send(:checklist_activity_transformer, activity)
        expect(result).to eq([])
      end

      it 'handles missing checklist_items in changes' do
        activity = {
          content: {
            associations: {
              checklistable: {
                item: { name: 'Test Service Item' }
              }
            },
            changes: {}
          }
        }.with_indifferent_access

        result = test_instance.send(:checklist_activity_transformer, activity)
        expect(result).to be_an(Array)
        expect(result).to be_empty
      end
    end

    describe '#build_separate_activities' do
      let(:activity) do
        {
          actor: actor,
          timestamp: timestamp
        }.with_indifferent_access
      end
      let(:service_item_name) { 'Test Service Item' }

      it 'builds separate activities for each valid checklist item change' do
        checklist_items = [
          { title: 'Item 1', checked: [false, true] },
          { title: 'Item 2', checked: [true, false] }
        ]

        result = test_instance.send(:build_separate_activities, activity, checklist_items, service_item_name)

        expect(result).to be_an(Array)
        expect(result.length).to eq(2)
        expect(result[0][:actor][:id]).to eq(actor[:id].to_i)
        expect(result[0][:actor][:name]).to eq(actor[:name])
        expect(result[0][:content]).to be_present
        expect(result[0][:sub_contents]).to eq([])
      end

      it 'skips items without valid checked_state' do
        checklist_items = [
          { title: 'Item 1', checked: [false, true] },
          { title: 'Item 2', checked: nil },
          { title: 'Item 3', checked: [false] }
        ]

        result = test_instance.send(:build_separate_activities, activity, checklist_items, service_item_name)

        expect(result.length).to eq(1)
      end

      it 'skips items without title' do
        checklist_items = [
          { title: 'Item 1', checked: [false, true] },
          { title: nil, checked: [false, true] },
          { title: '', checked: [false, true] }
        ]

        result = test_instance.send(:build_separate_activities, activity, checklist_items, service_item_name)

        # Empty string is truthy in Ruby, so `next unless checklist_item_title` won't skip it
        # The code only skips nil/false values, not empty strings
        # So we expect 2 items: one with 'Item 1' and one with empty string title
        expect(result.length).to eq(2)
        expect(result.map { |r| r[:content] }).to all(be_present)
      end

      it 'skips items when build_checklist_item_message returns nil' do
        checklist_items = [
          { title: 'Item 1', checked: [false, true] },
          { title: 'Item 2', checked: [true, true] }
        ]

        result = test_instance.send(:build_separate_activities, activity, checklist_items, service_item_name)

        expect(result.length).to eq(1)
      end

      it 'handles empty checklist_items array' do
        checklist_items = []

        result = test_instance.send(:build_separate_activities, activity, checklist_items, service_item_name)

        expect(result).to be_an(Array)
        expect(result).to be_empty
      end
    end

    describe '#valid_checked_change?' do
      it 'returns true for array with 2 elements' do
        result = test_instance.send(:valid_checked_change?, [false, true])
        expect(result).to be true
      end

      it 'returns false for array with 1 element' do
        result = test_instance.send(:valid_checked_change?, [false])
        expect(result).to be false
      end

      it 'returns false for array with more than 2 elements' do
        result = test_instance.send(:valid_checked_change?, [false, true, false])
        expect(result).to be false
      end

      it 'returns false for nil' do
        result = test_instance.send(:valid_checked_change?, nil)
        expect(result).to be false
      end

      it 'returns false for non-array' do
        result = test_instance.send(:valid_checked_change?, 'not an array')
        expect(result).to be false
      end
    end

    describe '#build_checklist_item_message' do
      let(:checklist_item_title) { 'Setup workstation' }
      let(:service_item_name) { 'Development Laptop' }

      before do
        allow(I18n).to receive(:t).and_call_original
        allow(I18n).to receive(:t).with('ticket_activities.requested_item.checklist.item_checked', anything) do |_key, options|
          "Checked the checklist item <strong>#{options[:item_title]}</strong> for <strong>#{options[:item_name]}</strong>"
        end
        allow(I18n).to receive(:t).with('ticket_activities.requested_item.checklist.item_unchecked', anything) do |_key, options|
          "Unchecked the checklist item <strong>#{options[:item_title]}</strong> for <strong>#{options[:item_name]}</strong>"
        end
      end

      it 'returns message when item is checked (false to true)' do
        checked_state = [false, true]
        result = test_instance.send(:build_checklist_item_message, checked_state, checklist_item_title, service_item_name)

        expect(result).to be_present
        expect(result).to include(checklist_item_title)
        expect(result).to include(service_item_name)
      end

      it 'returns message when item is unchecked (true to false)' do
        checked_state = [true, false]
        result = test_instance.send(:build_checklist_item_message, checked_state, checklist_item_title, service_item_name)

        expect(result).to be_present
        expect(result).to include(checklist_item_title)
        expect(result).to include(service_item_name)
      end

      it 'returns nil when item remains unchecked (false to false)' do
        checked_state = [false, false]
        result = test_instance.send(:build_checklist_item_message, checked_state, checklist_item_title, service_item_name)

        expect(result).to be_nil
      end

      it 'returns nil when item remains checked (true to true)' do
        checked_state = [true, true]
        result = test_instance.send(:build_checklist_item_message, checked_state, checklist_item_title, service_item_name)

        expect(result).to be_nil
      end
    end
  end
end
