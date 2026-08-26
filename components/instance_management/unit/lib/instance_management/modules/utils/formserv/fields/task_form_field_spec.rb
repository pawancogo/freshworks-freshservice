# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Utils
      module Formserv
        module Fields
          class Base
            attr_reader :filter_conditions, :field_key, :field_value

            def initialize(filter_conditions: {}, field_key:, field_value:)
              @filter_conditions = filter_conditions
              @field_key = field_key
              @field_value = field_value
            end

            def fetch_entity
              raise NotImplementedError, 'Subclasses must define fetch_entity'
            end
          end
        end
      end
    end
  end
end

require "#{ROOT}/components/instance_management/lib/instance_management/modules/utils/formserv/fields/task_form_field"

RSpec.describe InstanceManagement::Modules::Utils::Formserv::Fields::TaskFormField, type: :unit do

  let(:filter_conditions) { { module: :ticket } }
  let(:field_key) { :api_name }
  let(:field_value) { 'test_field' }
  let(:instance) do
    described_class.new(
      filter_conditions: filter_conditions,
      field_key: field_key,
      field_value: field_value
    )
  end

  let(:mock_account) { double('Account') }
  let(:mock_field1) { double('Field1', api_name: 'test_field', id: 1) }
  let(:mock_field2) { double('Field2', api_name: 'other_field', id: 2) }
  let(:fields_array) { [mock_field1, mock_field2] }

  let(:stub_account_class) { double('AccountClass') }
  let(:stub_task_form_helper_class) { double('TaskFormHelperClass') }

  before do
    stub_const('Account', stub_account_class)
    stub_const('Task::TaskFormHelper', stub_task_form_helper_class)
    allow(stub_account_class).to receive(:current).and_return(mock_account)
    allow(stub_task_form_helper_class).to receive(:active_task_form_fields).and_return(fields_array)
  end

  describe '#fetch_entity' do
    context 'when field is found' do
      it 'calls TaskFormHelper.active_task_form_fields with correct parameters' do
        expect(stub_task_form_helper_class).to receive(:active_task_form_fields).with(mock_account, :ticket)
        instance.fetch_entity
      end

      it 'returns the matching field when field_key matches field_value' do
        result = instance.fetch_entity
        expect(result).to eq(mock_field1)
      end

      it 'uses detect to find the matching field' do
        expect(fields_array).to receive(:detect).and_call_original
        instance.fetch_entity
      end

      context 'when field_key is :id' do
        let(:field_key) { :id }
        let(:field_value) { 1 }

        it 'matches field by id' do
          result = instance.fetch_entity
          expect(result).to eq(mock_field1)
        end
      end

      context 'when field_key is :api_name' do
        let(:field_key) { :api_name }
        let(:field_value) { 'test_field' }

        it 'matches field by api_name' do
          result = instance.fetch_entity
          expect(result).to eq(mock_field1)
        end
      end
    end

    context 'when field is not found' do
      let(:field_value) { 'non_existent_field' }

      it 'returns nil when no matching field exists' do
        result = instance.fetch_entity
        expect(result).to be_nil
      end

      it 'still calls TaskFormHelper.active_task_form_fields' do
        expect(stub_task_form_helper_class).to receive(:active_task_form_fields).with(mock_account, :ticket)
        instance.fetch_entity
      end
    end

    context 'when fields array is empty' do
      let(:fields_array) { [] }

      it 'returns nil' do
        result = instance.fetch_entity
        expect(result).to be_nil
      end
    end

    context 'with different module filter_conditions' do
      let(:filter_conditions) { { module: :change } }

      it 'passes the correct module to TaskFormHelper' do
        expect(stub_task_form_helper_class).to receive(:active_task_form_fields).with(mock_account, :change)
        instance.fetch_entity
      end
    end

    context 'when Account.current is nil' do
      before do
        allow(stub_account_class).to receive(:current).and_return(nil)
      end

      it 'passes nil to TaskFormHelper' do
        expect(stub_task_form_helper_class).to receive(:active_task_form_fields).with(nil, :ticket)
        instance.fetch_entity
      end
    end
  end
end
