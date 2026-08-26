# frozen_string_literal: true
require 'rails_helper'

module Csat
  RSpec.describe SurveyTriggerConditionCentralMethods do
    describe '#subject.new.modify_schedule_config' do
      include Csat::SurveyTriggerConditionCentralMethods

      let(:subject) { Class.new.include(described_class) }

      before do
        allow_any_instance_of(subject).to receive(:saved_change_to_event?).and_return(false)
        allow_any_instance_of(subject).to receive(:event).and_return(nil)
      end

      it 'updates condition[:field_type] to "nested_field" if field_type is "nested_child"' do
        condition = { name: 'nested_field', from: 'abc', to: 'xyz', field_type: 'nested_child' }
        allow(SurveyTriggerConditionHelper).to receive(:fetch_custom_field).with(condition).and_return(nil)
        subject.new.handle_ticket_fields(condition)
        expect(condition[:field_type]).to eq('nested_child')
        expect(condition[:value]).to be_nil
        expect(condition[:multilevel_label]).to be_nil
      end

      it 'updates condition[:field_type] to "nested_field" if field_type is "nested_child" - if custom field is present' do
        custom_field = double('CustomField', label: 'priority', field_type: 'custom_dropdown')
        condition = { name: 'nested_field', from: 'abc', to: 'xyz', field_type: 'nested_child' }
        obj = subject.new
        allow(SurveyTriggerConditionHelper).to receive(:fetch_custom_field).with(condition).and_return(custom_field)
        allow(obj).to receive(:update_condition_with_custom_field).with(condition, custom_field).and_return(true)
        allow(obj).to receive(:process_condition_value).with(condition, custom_field).and_return('value')
        obj.handle_ticket_fields(condition)
        expect(condition[:field_type]).to eq('nested_field')
        expect(condition[:value]).to eq('value')
        expect(condition[:multilevel_label]).to eq('priority')
      end

      it 'verify build_condition_hash when condition_key is nil' do
        allow_any_instance_of(subject).to receive(:saved_change_to_trigger_type?).and_return(false)
        config_changes = [
          { 'condition_data' => { nil => [{ some: 'data' }] } }
        ]
        result = subject.new.build_condition_hash(config_changes)
        expect(result.compact).to  be_empty
      end

      it 'does nothing when both old_config and new_config are nil' do
        old_config = nil
        new_config = nil
        subject.new.modify_schedule_config(old_config, new_config)
        expect(old_config).to be_nil
        expect(new_config).to be_nil
      end

      it 'modifies old_config when event is custom and saved_change_to_event? is true' do
        old_config = { 'schedule' => { key: 'value' } }
        new_config = nil
        allow_any_instance_of(subject).to receive(:saved_change_to_event?).and_return(true)
        allow_any_instance_of(subject).to receive(:event).and_return('custom')
        subject.new.modify_schedule_config(old_config, new_config)
        expect(old_config['schedule']).to eq({})
        expect(new_config).to be_nil
      end

      it 'does not modify old_config or new_config when event is custom but saved_change_to_event? is false' do
        old_config = { 'schedule' => { key: 'value' } }
        new_config = nil
        allow_any_instance_of(subject).to receive(:saved_change_to_event?).and_return(false)
        allow_any_instance_of(subject).to receive(:event).and_return('custom')
        subject.new.modify_schedule_config(old_config, new_config)
        expect(old_config['schedule']).to eq({ key: 'value' })
        expect(new_config).to be_nil
      end

      it 'sets schedule to empty hash for both configs when event is not custom' do
        old_config = { 'schedule' => { key: 'value' } }
        new_config = { 'schedule' => { another_key: 'another_value' } }
        allow_any_instance_of(subject).to receive(:event).and_return('year')
        subject.new.modify_schedule_config(old_config, new_config)
        expect(old_config['schedule']).to eq({})
        expect(new_config['schedule']).to eq({})
      end

      it 'modifies only existing config when event is not custom' do
        old_config = nil
        new_config = { 'schedule' => { another_key: 'another_value' } }
        allow_any_instance_of(subject).to receive(:event).and_return('year')
        subject.new.modify_schedule_config(old_config, new_config)
        expect(old_config).to be_nil
        expect(new_config['schedule']).to eq({})
      end

      context 'custom schedule create cases' do
        it 'return true if custom_schedule_create? is true' do
          old_value = { interval: 15 }
          new_value = { interval: 30 }
          changes = {}
          key = 'schedule'
          allow_any_instance_of(subject).to receive(:saved_change_to_trigger_type?).and_return(true)
          allow_any_instance_of(subject).to receive(:event).and_return('custom')
          subject.new.process_trigger_config_hash_changes(old_value, new_value, changes, key)
          expect(changes).to eq({ schedule: [nil, { interval: 30 }] })
        end

        it 'should send equal value to central for regulate' do
          old_value = { count: 5, expiry: 6 }
          new_value = { count: 5, expiry: 7 }
          changes = {}
          key = 'regulate'
          allow_any_instance_of(subject).to receive(:saved_change_to_trigger_type?).and_return(false)
          allow_any_instance_of(subject).to receive(:event).and_return('custom')
          subject.new.process_trigger_config_hash_changes(old_value, new_value, changes, key)
          expect(changes[:regulate][:count]).to eq([5, 5])
        end

        it 'should not add changes when value is same and key is not regulate' do
          old_value = { count: 5, expiry: 6 }
          new_value = { count: 5, expiry: 6 }
          changes = {}
          key = 'dummy'
          allow_any_instance_of(subject).to receive(:saved_change_to_trigger_type?).and_return(false)
          allow_any_instance_of(subject).to receive(:event).and_return('custom')
          subject.new.process_trigger_config_hash_changes(old_value, new_value, changes, key)
          expect(changes[:dummy]).to eq({})
        end

        it 'returns false if trigger_type is true and event is not custom' do
          allow_any_instance_of(subject).to receive(:saved_change_to_trigger_type?).and_return(true)
          allow_any_instance_of(subject).to receive(:event).and_return('year')
          expect(subject.new.custom_schedule_create?('schedule')).to eq(false)
        end

        it 'returns true if trigger_type is true and event is custom' do
          allow_any_instance_of(subject).to receive(:saved_change_to_trigger_type?).and_return(true)
          allow_any_instance_of(subject).to receive(:saved_change_to_event?).and_return(true)
          allow_any_instance_of(subject).to receive(:event).and_return('custom')
          expect(subject.new.custom_schedule_create?('schedule')).to eq(true)
        end

        it 'returns false if event changes is true and event is not custom' do
          allow_any_instance_of(subject).to receive(:saved_change_to_trigger_type?).and_return(false)
          allow_any_instance_of(subject).to receive(:saved_change_to_event?).and_return(true)
          allow_any_instance_of(subject).to receive(:event).and_return('year')
          expect(subject.new.custom_schedule_create?('schedule')).to eq(false)
        end

        it 'process condition when reporting_manager_id is Array' do
          condition = { name: 'reporting_manager_id', value: [ { id: 1 }, { id: 2 } ], operator: 'is' }
          subject.new.modify_required_field_values(condition)
          expect(condition[:value]).to eq(%w[1 2])
        end

        it 'process condition when reporting_manager_id is Hash' do
          condition = { name: 'reporting_manager_id', value: { id: 1 }, operator: 'is' }
          subject.new.modify_required_field_values(condition)
          expect(condition[:value]).to eq('1')
        end
      end
    end
  end
end
