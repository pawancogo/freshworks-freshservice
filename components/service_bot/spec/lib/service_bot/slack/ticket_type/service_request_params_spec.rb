# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Slack::TicketType::ServiceRequestParams do
  include Catalog::ItemHelper
  FIELD_TYPES = [:custom_text, :custom_dropdown, :custom_big_number, :custom_decimal, :custom_paragraph, :custom_date_time, :custom_checkbox, :nested_field]
  INITIAL_FIELDS = [:initial_date, :initial_option, :initial_time, :initial_value, :initial_checked]
  TEXT_FIELD_RESULTS = INITIAL_FIELDS + [:action_id, :block_id, :label, :placeholder, :required]
  NUMBER_RESULTS = INITIAL_FIELDS + [:action_id, :block_id, :label, :placeholder, :required, :validations]
  DEFAULT_RESULTS = INITIAL_FIELDS + [:action_id, :block_id, :label, :required]
  DATE_TIME_RESULTS = INITIAL_FIELDS + [:action_id, :block_id, :label, :required, :time_options]
  SELECT_RESULTS = INITIAL_FIELDS + [:action_id, :block_id, :choice_data, :label, :placeholder, :required, :select_type, :dispatch_action, :section_fields]
  NESTED_FIELD_RESULTS = INITIAL_FIELDS + [:field, :action_id, :required]
  NESTED_FIELD_CHOICE_RESULTS = [:name, :label, :nested_field_choices, :nested_fields]
  before { @agent.make_current }
  before_all do
    @account = @account.make_current
    @agent.make_current
    @category = create_service_category
    @item = create_catalog_item_with_custom_fields
  end

  def create_catalog_item_with_custom_fields
    item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = FIELD_TYPES.map { |type| get_field({ type: type }) }
    item_fields << get_field({ type: :custom_date_time, date_only: true })
    item.fields = item_fields
    item.save
    item
  end

  def section_field_data(field)
    {
      "#{field.name}": {
        "cs_test_dynamic_time": {
          "selectedTime": nil,
          "selectedConversation": nil,
          "selectedChannel": nil,
          "selectedOptions": nil,
          "selectedUsers": nil,
          "selectedChannels": nil,
          "selectedUser": nil,
          "type": "static_select",
          "selectedDate": nil,
          "selectedConversations": nil,
          "selectedOption": {
            "text": {
              "emoji": true,
              "text": "05:00 PM",
              "type": "plain_text"
            },
            "value": "true"
          },
          "value": nil
        }
      }
    }.with_indifferent_access
  end

  context 'when ServiceRequest form_field form input for slack modal' do
    it 'returns service request form_field for text_field' do
      fields = @item.servicebot_fields
      fields.each do |field|
        response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(field: field, params: {}).call
        case field.dom_type.to_sym
        when :dropdown
          expect(response.keys).to match_array(SELECT_RESULTS)
        when :date
          date_results = (field.field_options['date_only'] == 'true') ? DEFAULT_RESULTS : DATE_TIME_RESULTS
          expect(response.keys).to match_array(date_results)
        when :checkbox, :paragraph
          expect(response.keys).to match_array(DEFAULT_RESULTS)
        when :number, :decimal
          expect(response.keys).to match_array(NUMBER_RESULTS)
        when :dropdown_blank
          expect(response.keys).to match_array(NESTED_FIELD_RESULTS)
          expect(response[:field].keys).to match_array(NESTED_FIELD_CHOICE_RESULTS)
        else
          expect(response.keys).to match_array(TEXT_FIELD_RESULTS)
        end
      end
    end
  end

  describe '#place_holder' do
    let(:field_ph) { 'Custom Placeholder' }
    subject { described_class.new(field: 'example_field', params: {}) }

    context 'when placeholder is present' do
      it 'returns the trimmed place holder' do
        allow(subject).to receive(:trim_place_holder).and_return('Custom Placeholder')
        expect(subject.send(:place_holder, field_ph)).to eq('Custom Placeholder')
      end
    end

    context 'when placeholder is not present' do
      let(:field_ph) { nil }
      it 'returns the default place holder' do
        expect(subject.send(:place_holder, field_ph)).to eq(I18n.t('answer_bot.templates.write_something'))
      end
    end
  end

  describe '#initial_values' do
    context 'when field_value_map is passed in params' do
      context 'when field is of type text' do
        it 'returns the service_request_params with initial values' do
          field = @item.servicebot_fields.find { |current_field| current_field.field_type.eql?('custom_text') }
          response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(
            field: field,
            params: { field_value_map: { field.name => 'initial text' } }.with_indifferent_access
          ).call
          expect(response[:initial_value]).to eq('initial text')
        end
      end
      context 'when field is of type paragraph' do
        it 'returns the service_request_params with initial values' do
          field = @item.servicebot_fields.find { |current_field| current_field.field_type.eql?('custom_text') }
          response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(
            field: field,
            params: { field_value_map: { field.name => 'paragraph input' } }.with_indifferent_access
          ).call
          expect(response[:initial_value]).to eq('paragraph input')
        end
      end
      context 'when field is of type dropdown' do
        it 'returns the service_request_params with initial values' do
          field = @item.servicebot_fields.find { |current_field| current_field.field_type.eql?('custom_dropdown') }
          response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(
            field: field,
            params: { field_value_map: { field.name => 'Dropdown value' } }.with_indifferent_access
          ).call
          expect(response[:initial_option].deep_symbolize_keys).to eq({ value: 'Dropdown value', id: 'Dropdown value' })
        end
        context 'when initial option is not passed' do
          it 'does not set the initial option' do
            field = @item.servicebot_fields.find { |current_field| current_field.field_type.eql?('custom_dropdown') }
            response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(
              field: field,
              params: {}
            ).call
            expect(response[:initial_option]).to eq(nil)
          end
        end
      end
      context 'when field is of type date only' do
        it 'returns the service_request_params with initial values' do
          field = @item.servicebot_fields.find { |current_field| current_field.field_type.eql?('custom_date') && current_field.date_only? }
          response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(
            field: field,
            params: { field_value_map: { field.name => '2023-07-19T14:52:20+05:30' } }.with_indifferent_access
          ).call
          expect(response[:initial_date]).to eq('2023-07-19')
        end
      end
      context 'when field is of type date with time info' do
        it 'returns the service_request_params with initial values' do
          field = @item.servicebot_fields.find { |current_field| current_field.field_type.eql?('custom_date') && !current_field.date_only? }
          response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(
            field: field,
            params: { field_value_map: { field.name => '2023-07-19T14:52:20+05:30' } }.with_indifferent_access
          ).call
          expect(response.slice(:initial_date, :initial_time)).to eq({ initial_date: '2023-07-19', initial_time: { value: '02:45 PM', id: '02:45 PM' } })
        end
      end
    end

    context 'when item contains section field' do
      context 'when dom_type is dropdown with section field' do
        it 'matches response keys' do
          item = create_service_item_with_dynamic_section(create_service_category.id)
          response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(field: item.servicebot_fields[0], params: {}).call
          expect(response.keys).to match_array(SELECT_RESULTS)
        end
      end

      context 'when dropdown contains section field data' do
        it 'matches response keys' do
          item = create_service_item_with_dynamic_section(create_service_category.id)
          response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(field: item.servicebot_fields[0], params: { state: section_field_data(item.servicebot_fields[0]) }).call
          expect(response.keys).to match_array(SELECT_RESULTS + [:state])
        end
      end

      context 'when dropdown contains section field data with no value' do
        it 'matches response keys' do
          item = create_service_item_with_dynamic_section(create_service_category.id)
          response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(field: item.servicebot_fields[0], params: { state: {} }).call
          expect(response.keys).to match_array(SELECT_RESULTS + [:state])
        end
      end
    end

    context 'when dom_type is custom multi select dropdown' do
      it 'matches response keys' do
        item = create_service_item_with_multiselect_dropdown_field(create_service_category.id)
        response = ServiceBot::Slack::TicketType::ServiceRequestParams.new(field: item.servicebot_fields[0], params: {}).call
        expect(response.keys).to match_array(SELECT_RESULTS)
      end
    end
  end
end
