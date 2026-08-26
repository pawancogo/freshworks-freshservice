# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AuditLog::Transformers::UserFieldConditionsTransformer, type: :helper do

  let(:dummy_class) do
    Class.new do
      include AuditLog::Transformers::UserFieldConditionsTransformer
      include AuditLog::Transformers::EnhancedLevelAgreement

      attr_accessor :translated_keys

      def initialize
        @translated_keys = {}
      end

      def t(key, options = {})
        "translated_#{key}"
      end
    end
  end

  let(:transformer) { dummy_class.new }
  let(:account) { @account.make_current }
  let(:departments) { instance_double('ActiveRecord::Associations::CollectionProxy') }
  let(:groups) { instance_double('ActiveRecord::Associations::CollectionProxy') }
  let(:locations) { instance_double('ActiveRecord::Associations::CollectionProxy') }

  describe 'USER_FIELD_TRANSLATIONS' do
    it 'contains the expected translation keys' do
      expected_keys = {
        department_ids: 'user.department',
        location_id: 'user.location',
        requester_group_ids: 'ticket.group',
        vip_user: 'user.vip_user'
      }

      expect(AuditLog::Transformers::UserFieldConditionsTransformer::USER_FIELD_TRANSLATIONS).to eq(expected_keys)
    end
  end

  describe '#get_requester_field_translation_keys' do
    before do
      allow(I18n).to receive(:t).with('user.department').and_return('Department')
      allow(I18n).to receive(:t).with('user.location').and_return('Location')
      allow(I18n).to receive(:t).with('ticket.group').and_return('Group')
      allow(I18n).to receive(:t).with('user.vip_user').and_return('VIP User')
    end

    it 'returns translated values for all user field keys' do
      result = transformer.send(:get_requester_field_translation_keys)

      expected = {
        department_ids: 'Department',
        location_id: 'Location',
        requester_group_ids: 'Group',
        vip_user: 'VIP User'
      }

      expect(result).to eq(expected)
    end
  end

  describe '#translate_user_field_values' do
    context 'when value is an array' do
      let(:value) { %w[value1 value2] }
      let(:key) { 'department_ids' }

      before do
        allow(transformer).to receive(:translate_user_field_value).with('department_ids', 'value1').and_return('Department 1')
        allow(transformer).to receive(:translate_user_field_value).with('department_ids', 'value2').and_return('Department 2')
      end

      it 'translates each value and joins them into a sentence' do
        result = transformer.send(:translate_user_field_values, value, key)
        expect(result).to eq('Department 1 and Department 2')
      end
    end

    context 'when value is not an array' do
      let(:value) { 'single_value' }
      let(:key) { 'location_id' }

      before do
        allow(transformer).to receive(:translate_user_field_value).with('location_id', 'single_value').and_return('Single Location')
      end

      it 'translates the single value' do
        result = transformer.send(:translate_user_field_values, value, key)
        expect(result).to eq('Single Location')
      end
    end
  end

  describe '#translate_user_field_value' do
    context 'when key is department_ids' do
      let(:key) { 'department_ids' }
      let(:value) { [1, 2] }

      before do
        allow(transformer).to receive(:translate_user_entity_values).with('department_ids', [1, 2]).and_return('Dept A, Dept B')
      end

      it 'calls translate_user_entity_values' do
        result = transformer.send(:translate_user_field_value, key, value)
        expect(result).to eq('Dept A, Dept B')
      end
    end

    context 'when key is requester_group_ids' do
      let(:key) { 'requester_group_ids' }
      let(:value) { [3, 4] }

      before do
        allow(transformer).to receive(:translate_user_entity_values).with('requester_group_ids', [3, 4]).and_return('Group X, Group Y')
      end

      it 'calls translate_user_entity_values' do
        result = transformer.send(:translate_user_field_value, key, value)
        expect(result).to eq('Group X, Group Y')
      end
    end

    context 'when key is location_id' do
      let(:key) { 'location_id' }
      let(:value) { 5 }

      before do
        allow(transformer).to receive(:translate_user_entity_values).with('location_id', 5).and_return('Main Office')
      end

      it 'calls translate_user_entity_values' do
        result = transformer.send(:translate_user_field_value, key, value)
        expect(result).to eq('Main Office')
      end
    end

    context 'when key is vip_user' do
      let(:key) { 'vip_user' }
      let(:value) { true }

      it 'calls translation method' do
        allow(transformer).to receive(:t).with('true').and_return('Yes')

        result = transformer.send(:translate_user_field_value, key, value)
        expect(result).to eq('Yes')
      end
    end

    context 'when key is something else' do
      let(:key) { 'unknown_field' }
      let(:value) { 'some_value' }

      it 'returns the value as is' do
        result = transformer.send(:translate_user_field_value, key, value)
        expect(result).to eq('some_value')
      end
    end
  end

  describe '#translate_user_entity_values' do
    context 'when value is blank' do
      let(:key) { 'department_ids' }
      let(:value) { '' }

      it 'returns the original value' do
        result = transformer.send(:translate_user_entity_values, key, value)
        expect(result).to eq('')
      end
    end

    context 'when value is nil' do
      let(:key) { 'department_ids' }
      let(:value) { nil }

      it 'returns the original value' do
        result = transformer.send(:translate_user_entity_values, key, value)
        expect(result).to eq(nil)
      end
    end

    context 'when key is department_ids' do
      let(:key) { 'department_ids' }
      let(:value) { [1, 2] }

      before do
        allow(departments).to receive(:where).with(id: [1, 2]).and_return(departments)
        allow(departments).to receive(:pluck).with(:name).and_return(%w[Engineering Sales])
      end

      it 'fetches department names and joins them' do
        allow(::Account).to receive_message_chain(:current, :departments).and_return(departments)
        result = transformer.send(:translate_user_entity_values, key, value)
        expect(result).to eq('Engineering, Sales')
      end
    end

    context 'when key is requester_group_ids' do
      let(:key) { 'requester_group_ids' }
      let(:value) { [3, 4] }

      before do
        allow(groups).to receive(:where).with(id: [3, 4]).and_return(groups)
        allow(groups).to receive(:pluck).with(:name).and_return(%w[Support Development])
      end

      it 'fetches group names and joins them' do
        allow(::Account).to receive_message_chain(:current, :groups).and_return(groups)
        result = transformer.send(:translate_user_entity_values, key, value)
        expect(result).to eq('Support, Development')
      end
    end

    context 'when key is location_id' do
      let(:key) { 'location_id' }
      let(:value) { 5 }
      let(:location) { instance_double('Location', name: 'Main Office') }

      before do
        allow(locations).to receive(:find_by).with(id: 5).and_return(location)
      end

      it 'fetches location name' do
        allow(::Account).to receive_message_chain(:current, :cmdb_locations).and_return(locations)
        result = transformer.send(:translate_user_entity_values, key, value)
        expect(result).to eq('Main Office')
      end
    end

    context 'when key is location_id but location not found' do
      let(:key) { 'location_id' }
      let(:value) { 999 }

      before do
        allow(locations).to receive(:find_by).with(id: 999).and_return(nil)
      end

      it 'returns the original value' do
        allow(::Account).to receive_message_chain(:current, :cmdb_locations).and_return(locations)
        result = transformer.send(:translate_user_entity_values, key, value)
        expect(result).to eq(999)
      end
    end

    context 'when key is unknown' do
      let(:key) { 'unknown_key' }
      let(:value) { 'some_value' }

      it 'returns the original value' do
        result = transformer.send(:translate_user_entity_values, key, value)
        expect(result).to eq('some_value')
      end
    end
  end

  describe 'integration scenarios' do

    context 'when translating VIP user status' do
      let(:transformer) { dummy_class.new }

      before do
        allow(transformer).to receive(:t).with('true').and_return('Yes')
        allow(transformer).to receive(:t).with('false').and_return('No')
      end

      it 'correctly translates boolean values' do
        expect(transformer.send(:translate_user_field_value, 'vip_user', true)).to eq('Yes')
        expect(transformer.send(:translate_user_field_value, 'vip_user', false)).to eq('No')
      end
    end
  end
end
