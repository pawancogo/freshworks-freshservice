# frozen_string_literal: true

require "#{ROOT}/components/task/lib/task/services/business_rule/serializers/meta_info_serializer.rb"

RSpec.describe Task::Services::BusinessRule::Serializers::MetaInfoSerializer, type: :unit do
  let(:entity) { double('Entity') }
  let(:account) { double('Account') }
  let(:options) { { module_type: 'task', parent_model: 'ticket' } }
  let(:serializer) { described_class.new(entity: entity, options: options, account: account) }

  describe '#initialize' do
    it 'initializes with entity' do
      expect(serializer.entity).to eq(entity)
    end

    it 'initializes with options' do
      expect(serializer.options).to eq(options)
    end

    it 'initializes with account' do
      expect(serializer.account).to eq(account)
    end

    it 'defaults account to Account.current when not provided' do
      stub_const('Account', double('Account', current: account))
      serializer = described_class.new(entity: entity, options: options)
      expect(serializer.account).to eq(account)
    end
  end

  describe '#meta_info' do
    let(:default_field) do
      double('Field',
             default?: true,
             name: 'status',
             label: 'Status',
             field_type: :custom_dropdown,
             choices_hash: { 'open' => 'Open', 'closed' => 'Closed' })
    end
    let(:custom_text_field) do
      double('Field',
             default?: false,
             name: 'cf_custom_text',
             label: 'Custom Text',
             field_type: :custom_text)
    end
    let(:custom_checkbox_field) do
      double('Field',
             default?: false,
             name: 'cf_checkbox',
             label: 'Custom Checkbox',
             field_type: :custom_checkbox)
    end
    let(:custom_dropdown_choice1) do
      double('Choice').tap do |choice|
        allow(choice).to receive(:value).and_return('option1')
        allow(choice).to receive(:id).and_return(1)
        allow(choice).to receive(:dig).with(:id).and_return(1)
        allow(choice).to receive(:[]).with(:id).and_return(1)
      end
    end
    let(:custom_dropdown_choice2) do
      double('Choice').tap do |choice|
        allow(choice).to receive(:value).and_return('option2')
        allow(choice).to receive(:id).and_return(2)
        allow(choice).to receive(:dig).with(:id).and_return(2)
        allow(choice).to receive(:[]).with(:id).and_return(2)
      end
    end
    let(:custom_dropdown_field) do
      double('Field',
             default?: false,
             name: 'cf_dropdown',
             label: 'Custom Dropdown',
             field_type: :custom_dropdown,
             choices: [custom_dropdown_choice1, custom_dropdown_choice2])
    end

    before do
      stub_const('RequestStore', double('RequestStore'))
      allow(RequestStore).to receive(:delete).with(:task_business_rule_dependency_status).and_return(nil)
      allow(account).to receive(:task_fields_from_cache).with(:ticket).and_return([
        default_field,
        custom_text_field,
        custom_checkbox_field,
        custom_dropdown_field
      ])
      allow(entity).to receive(:[]).with('status').and_return('open')
      allow(entity).to receive(:[]).with('cf_custom_text').and_return('text value')
      allow(entity).to receive(:[]).with('cf_checkbox').and_return(true)
      allow(entity).to receive(:[]).with('cf_dropdown').and_return('option1')
    end

    it 'returns meta_info hash with module_type as key' do
      result = serializer.meta_info

      expect(result).to be_a(Hash)
      expect(result).to have_key(:task)
      expect(result[:task]).to be_a(Hash)
    end

    it 'includes all field information' do
      result = serializer.meta_info

      expect(result[:task]).to have_key('status')
      expect(result[:task]).to have_key('cf_custom_text')
      expect(result[:task]).to have_key('cf_checkbox')
      expect(result[:task]).to have_key('cf_dropdown')
    end

    it 'builds correct info hash structure for each field' do
      result = serializer.meta_info

      field_info = result[:task]['status']
      expect(field_info).to have_key(:label)
      expect(field_info).to have_key(:display_name)
      expect(field_info).to have_key(:field_type)
      expect(field_info).to have_key(:default_field)
      expect(field_info).to have_key(:action_value)
      expect(field_info).to have_key(:condition_value)
      expect(field_info).to have_key(:default_value)
    end
  end

  describe '#build_default_field_info' do
    let(:field) do
      double('Field',
             default?: true,
             name: 'status',
             label: 'Status',
             field_type: :custom_dropdown,
             choices_hash: { 'open' => 'Open' })
    end

    before do
      stub_const('RequestStore', double('RequestStore'))
      allow(RequestStore).to receive(:delete).with(:task_business_rule_dependency_status).and_return(nil)
      allow(account).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
      allow(entity).to receive(:[]).with('status').and_return('open')
    end

    it 'sets default_field to true' do
      result = serializer.meta_info
      field_info = result[:task]['status']

      expect(field_info[:default_field]).to be true
    end

    it 'uses entity value for both action_value and condition_value' do
      result = serializer.meta_info
      field_info = result[:task]['status']

      expect(field_info[:action_value]).to eq('open')
      expect(field_info[:condition_value]).to eq('open')
    end

    context 'when field is status' do
      before do
        stub_const('RequestStore', double('RequestStore'))
        allow(RequestStore).to receive(:delete).with(:task_business_rule_dependency_status).and_return(nil)
      end

      it 'sets default_value from choices_hash first key' do
        result = serializer.meta_info
        field_info = result[:task]['status']

        expect(field_info[:default_value]).to eq('open')
      end
    end

    context 'when field is not status or notify_before' do
      let(:field) do
        double('Field',
               default?: true,
               name: 'title',
               label: 'Title',
               field_type: :text,
               choices_hash: {})
      end

      before do
        allow(account).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        allow(entity).to receive(:[]).with('title').and_return('Task Title')
      end

      it 'sets default_value to nil' do
        result = serializer.meta_info
        field_info = result[:task]['title']

        expect(field_info[:default_value]).to be_nil
      end
    end
  end

  describe '#build_custom_field_info' do
    context 'with custom_checkbox field' do
      let(:field) do
        double('Field',
               default?: false,
               name: 'cf_checkbox',
               label: 'Custom Checkbox',
               field_type: :custom_checkbox)
      end

      before do
        allow(account).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        allow(entity).to receive(:[]).with('cf_checkbox').and_return(true)
      end

      it 'sets default_value to false' do
        result = serializer.meta_info
        field_info = result[:task]['cf_checkbox']

        expect(field_info[:default_value]).to eq(false)
        expect(field_info[:default_field]).to be false
      end
    end

    context 'with custom_dropdown field' do
      let(:choice1) do
        double('Choice').tap do |choice|
          allow(choice).to receive(:value).and_return('option1')
          allow(choice).to receive(:id).and_return(1)
          allow(choice).to receive(:dig).with(:id).and_return(1)
          allow(choice).to receive(:[]).with(:id).and_return(1)
        end
      end
      let(:choice2) do
        double('Choice').tap do |choice|
          allow(choice).to receive(:value).and_return('option2')
          allow(choice).to receive(:id).and_return(2)
          allow(choice).to receive(:dig).with(:id).and_return(2)
          allow(choice).to receive(:[]).with(:id).and_return(2)
        end
      end
      let(:field) do
        double('Field',
               default?: false,
               name: 'cf_dropdown',
               label: 'Custom Dropdown',
               field_type: :custom_dropdown,
               choices: [choice1, choice2])
      end

      before do
        allow(account).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        allow(entity).to receive(:[]).with('cf_dropdown').and_return(1)
      end

      it 'finds choice id from choices based on value' do
        result = serializer.meta_info
        field_info = result[:task]['cf_dropdown']

        expect(field_info[:action_value]).to eq(1)
        expect(field_info[:condition_value]).to eq(1)
        expect(field_info[:default_value]).to be_nil
      end
    end

    context 'with other custom field types' do
      let(:field) do
        double('Field',
               default?: false,
               name: 'cf_text',
               label: 'Custom Text',
               field_type: :custom_text)
      end

      before do
        allow(account).to receive(:task_fields_from_cache).with(:ticket).and_return([field])
        allow(entity).to receive(:[]).with('cf_text').and_return('text value')
      end

      it 'sets default_value to nil' do
        result = serializer.meta_info
        field_info = result[:task]['cf_text']

        expect(field_info[:default_value]).to be_nil
        expect(field_info[:action_value]).to eq('text value')
        expect(field_info[:condition_value]).to eq('text value')
      end
    end
  end

  describe '#build_info_hash' do
    let(:field) do
      double('Field',
             label: 'Test Field',
             field_type: :custom_text)
    end

    it 'builds correct hash structure' do
      result = serializer.send(:build_info_hash, field, 'action_val', 'condition_val', true, 'default_val')

      expect(result).to eq({
        label: 'Test Field',
        display_name: 'Test Field',
        field_type: :custom_text,
        default_field: true,
        action_value: 'action_val',
        condition_value: 'condition_val',
        default_value: 'default_val'
      })
    end
  end

  describe '#default_choice_val' do
    context 'when field name is status' do
      let(:field) do
        double('Field',
               name: 'status',
               choices_hash: { 'open' => 'Open', 'closed' => 'Closed' })
      end

      before do
        stub_const('RequestStore', double('RequestStore'))
        allow(RequestStore).to receive(:delete).with(:task_business_rule_dependency_status).and_return(nil)
      end

      it 'returns first key from choices_hash' do
        result = serializer.send(:default_choice_val, field)
        expect(result).to eq('open')
      end

      it 'returns nil when choices_hash is empty' do
        allow(field).to receive(:choices_hash).and_return({})
        result = serializer.send(:default_choice_val, field)
        expect(result).to be_nil
      end

      it 'returns RequestStore value when present' do
        allow(RequestStore).to receive(:delete).with(:task_business_rule_dependency_status).and_return('cached_value')
        result = serializer.send(:default_choice_val, field)
        expect(result).to eq('cached_value')
      end
    end

    context 'when field name is notify_before' do
      let(:field) do
        double('Field',
               name: 'notify_before',
               choices_hash: { '1' => '1 hour', '2' => '2 hours' })
      end

      it 'returns first key from choices_hash' do
        result = serializer.send(:default_choice_val, field)
        expect(result).to eq(1)
      end

      it 'returns nil when choices_hash is empty' do
        allow(field).to receive(:choices_hash).and_return({})
        result = serializer.send(:default_choice_val, field)
        expect(result).to be_nil
      end
    end

    context 'when field name is not status or notify_before' do
      let(:field) do
        double('Field',
               name: 'title',
               choices_hash: { 'value' => 'Label' })
      end

      it 'returns nil' do
        result = serializer.send(:default_choice_val, field)
        expect(result).to be_nil
      end
    end
  end

  describe '#task_fields' do
    let(:fields) { [double('Field', name: 'status')] }

    context 'when taskable_type is present' do
      it 'calls account.task_fields_from_cache with taskable_type' do
        test_account = double('Account')
        test_serializer = described_class.new(entity: entity, options: options, account: test_account)
        expect(test_account).to receive(:task_fields_from_cache).with(:ticket).and_return(fields)

        test_serializer.send(:task_fields)
      end

      it 'returns fields from cache' do
        test_account = double('Account')
        test_serializer = described_class.new(entity: entity, options: options, account: test_account)
        allow(test_account).to receive(:task_fields_from_cache).with(:ticket).and_return(fields)

        result = test_serializer.send(:task_fields)
        expect(result).to eq(fields)
      end
    end

    context 'when taskable_type is blank' do
      let(:blank_options) { { module_type: 'task', parent_model: nil } }
      let(:blank_serializer) { described_class.new(entity: entity, options: blank_options, account: account) }

      it 'returns empty array' do
        result = blank_serializer.send(:task_fields)
        expect(result).to eq([])
      end
    end

    context 'when task_fields_from_cache raises error' do
      let(:logger) { double('Logger') }
      let(:test_account) { double('Account') }
      let(:test_serializer) { described_class.new(entity: entity, options: options, account: test_account) }

      before do
        allow(test_account).to receive(:task_fields_from_cache).and_raise(StandardError.new('Cache error'))
        stub_const('Rails', double('Rails', logger: logger))
        allow(logger).to receive(:error)
      end

      it 'returns empty array without logging (rescue swallows error)' do
        result = test_serializer.send(:task_fields)
        expect(result).to eq([])
      end
    end
  end

  describe '#module_type' do
    it 'converts module_type to symbol' do
      result = serializer.send(:module_type)
      expect(result).to eq(:task)
    end

    it 'handles string module_type' do
      options[:module_type] = 'problem'
      result = serializer.send(:module_type)
      expect(result).to eq(:problem)
    end
  end

  describe '#taskable_type' do
    it 'returns parent_model from options' do
      result = serializer.send(:taskable_type)
      expect(result).to eq('ticket')
    end

    it 'memoizes taskable_type' do
      serializer.send(:taskable_type)
      expect(options).not_to receive(:[])
      serializer.send(:taskable_type)
    end
  end
end
