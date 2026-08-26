# frozen_string_literal: true
require 'spec_helper'

describe BusinessRules::Helper::ServiceRequestExecutorHelper do
  include ContactFieldsHelper
  include Catalog::ItemHelper

  before_all { BusinessRule.delete_all }

  context 'service request BR execution' do
    before(:each) do
      @helper_object = Object.new.extend(BusinessRules::Helper::ServiceRequestExecutorHelper)
      @item = create_service_item(Account.current.catalog_categories.last.id)
      @item.fields = [get_field({type: :nested_field})]
      @item.save!
      @service_request = create_service_request
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
    end

    it 'should process all type condition' do
      all_cond_data = {'all': [{'name' => 'drop_1', 'value' => 'First Choice', 'operator' => 'is', 'evaluate_on' => 'service_request'}, {'name' => 'drop_1', 'value' => 'First Choice', 'operator' => 'is', 'evaluate_on' => 'current_enity'}, {'name' => 'drop_1', 'value' => 'First Choice', 'operator' => 'is', 'evaluate_on' => 'current_user'}]}
      action_data = {'action' => [{'name' => ['sample_field'], 'property' => 'enable'}]}
      all_br = test_br(all_cond_data, action_data)
      all_rule = {
        actor: :requester,
        page: :new_form,
        condition: all_br.condition_data,
        action: all_br.action_data,
        reverse: all_br.reversible?,
        validation: all_br.validation?,
        item_id: @item.id
      }
      response = @helper_object.safe_send(:service_request_business_rules_conditions, all_rule)
      expect(response[1][0].key?(:subconditions)).to be(true)
      expect(response[1][0].dig(:subconditions, @item.id.to_s).first.deep_stringify_keys).to eq(all_cond_data[:all][0].except('evaluate_on'))
      all_br.destroy
    end
    it 'should process any type condition' do
      any_cond_data = {'any': [{'name' => 'drop_1', 'value' => 'First Choice', 'operator' => 'is', 'evaluate_on' => 'service_request'}, {'name' => 'drop_1', 'value' => 'First Choice', 'operator' => 'is', 'evaluate_on' => 'current_enity'}, {'name' => 'drop_1', 'value' => 'First Choice', 'operator' => 'is', 'evaluate_on' => 'current_user'}]}
      action_data = {'action' => [{'name' => ['sample_field'], 'property' => 'enable'}]}
      any_br = test_br(any_cond_data, action_data)
      any_rule = {
        actor: :requester,
        page: :new_form,
        condition: any_br.condition_data,
        action: any_br.action_data,
        reverse: any_br.reversible?,
        validation: any_br.validation?,
        item_id: @item.id
      }
      response = @helper_object.safe_send(:service_request_business_rules_conditions, any_rule)
      expect(response[1][0].key?(:subconditions)).to be(true)
      expect(response[1][0].dig(:subconditions, @item.id.to_s).first.deep_stringify_keys).to eq(any_cond_data[:any][0].except('evaluate_on'))
      any_br.destroy
    end
    it 'should process condition without sr condition' do
      any_cond_data = {'any': [{'name' => 'drop_1', 'value' => 'First Choice', 'operator' => 'is', 'evaluate_on' => 'current_user'}]}
      action_data = {'action' => [{'name' => ['sample_field'], 'property' => 'enable'}]}
      any_br = test_br(any_cond_data, action_data)
      any_rule = {
        actor: :requester,
        page: :new_form,
        condition: any_br.condition_data,
        action: any_br.action_data,
        reverse: any_br.reversible?,
        validation: any_br.validation?,
        item_id: @item.id
      }
      response = @helper_object.safe_send(:service_request_business_rules_conditions, any_rule)
      expect(response[1][0].key?(:subconditions)).to be(false)
      expect(response[1][0][:value]).to eq('First Choice')
      any_br.destroy
    end
    it 'should validate date fields' do
      field_name = @requested_item.safe_send(:custom_field_names).first
      contact_field = Account.current.contact_form.contact_fields.last
      any_cond_data = {'any': [{'name' => 'date_1', 'value' => "service_request.#{field_name}", 'operator' => 'is', 'placeholder' => 'true', 'evaluate_on' => 'service_request', 'field_type' => 'custom_date'},
        {'name' => 'date_1', 'value' => "current_user.#{contact_field.name}", 'operator' => 'is', 'placeholder' => 'true', 'evaluate_on' => 'current_user', 'field_type' => 'custom_date'},
        {'name' => 'date_1', 'value' => "requester.#{contact_field.name}", 'operator' => 'is', 'placeholder' => 'true', 'evaluate_on' => 'requester', 'field_type' => 'custom_date'},
        {'name' => 'date_1', 'value' => "requested_for.#{contact_field.name}", 'operator' => 'is', 'placeholder' => 'true', 'evaluate_on' => 'requester', 'field_type' => 'custom_date'},
        {'name' => 'date_1', 'value' => 'system.current_date', 'operator' => 'is', 'placeholder' => 'true', 'evaluate_on' => 'requester', 'field_type' => 'custom_date'}]}
      action_data = {'action' => [{'name' => ['sample_field'], 'property' => 'enable'}]}
      any_br = test_br(any_cond_data, action_data)
      any_rule = {
        actor: :requester,
        page: :new_form,
        condition: any_br.condition_data,
        action: any_br.action_data,
        reverse: any_br.reversible?,
        validation: any_br.validation?,
        item_id: @item.id
      }
      Account.current.users.last.make_current
      date_format = Account.current.date_type(:short_day_separated)
      date = Time.zone.now.try(:strftime, date_format).to_s
      allow_any_instance_of(Catalog::RequestedItem).to receive(:custom_field_values).and_return({field_name => Time.zone.now})
      allow_any_instance_of(User).to receive(contact_field.name.to_sym).and_return(Time.zone.now)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return(Account.current.requested_catalog_items.where(item_id: @item.id))
      @helper_object.instance_variable_set(:@current_entity, @service_request)
      @helper_object.instance_variable_set(:@entity, @service_request)
      response = @helper_object.safe_send(:service_request_business_rules_conditions, any_rule)
      expect(response[1][0].key?(:subconditions)).to be(true)
      expect(response[1][0].dig(:subconditions, @item.id.to_s).first[:value]).to eq(date)
      expect(response[1][1][:value]).to eq(date)
      expect(response[1][2][:value]).to eq(date)
      expect(response[1][3][:value]).to eq(date)
      expect(response[1][4][:value]).to eq(date)
      any_br.destroy
    end

    context 'attachment condition metadata' do
      before(:each) do
        @attachment_service_request = create_service_request
        @helper_object.instance_variable_set(:@entity, @attachment_service_request)
        @helper_object.instance_variable_set(:@current_entity, @attachment_service_request)
        @helper_object.instance_variable_set(:@params, {})
      end

      it 'should resolve attachment metadata for service_request condition' do
        item = create_service_item(Account.current.catalog_categories.last.id)
        item.fields = [get_field({type: :custom_attachment, max_attachment_limit: 3})]
        item.save!
        requested_item = create_catalog_requested_item(@attachment_service_request.id, item.id, 1)
        attachment_field = item.flat_fields.detect(&:attachment_field?)
        condition = { 'name' => attachment_field.name, 'operator' => 'is_empty', 'field_type' => 'no_value', 'evaluate_on' => 'service_request' }
        @helper_object.instance_variable_set(:@params, { requested_item_id: requested_item.id })
        @helper_object.safe_send(:resolve_attachment_condition_metadata, item.id, condition)
        expect(condition['field_type']).to eq('custom_attachment')
        expect(condition['column_name']).to eq(attachment_field.column_name)
      end

      it 'should resolve attachment metadata for current_entity condition' do
        item = create_service_item(Account.current.catalog_categories.last.id)
        item.fields = [get_field({type: :custom_attachment, max_attachment_limit: 3})]
        item.save!
        requested_item = create_catalog_requested_item(@attachment_service_request.id, item.id, 1)
        attachment_field = item.flat_fields.detect(&:attachment_field?)
        condition = { 'name' => attachment_field.name, 'operator' => 'is_not_empty', 'field_type' => 'no_value', 'evaluate_on' => 'current_entity' }
        @helper_object.instance_variable_set(:@params, { requested_item_id: requested_item.id })
        @helper_object.safe_send(:resolve_attachment_condition_metadata, item.id, condition)
        expect(condition['field_type']).to eq('custom_attachment')
        expect(condition['column_name']).to eq(attachment_field.column_name)
      end

      it 'should not resolve attachment metadata for non attachment field' do
        item = create_service_item(Account.current.catalog_categories.last.id)
        item.fields = [get_field({type: :custom_text})]
        item.save!
        requested_item = create_catalog_requested_item(@attachment_service_request.id, item.id, 1)
        text_field = item.flat_fields.detect { |field| !field.attachment_field? }
        condition = { 'name' => text_field.name, 'operator' => 'is_empty', 'field_type' => 'no_value', 'evaluate_on' => 'service_request' }
        @helper_object.instance_variable_set(:@params, { requested_item_id: requested_item.id })
        @helper_object.safe_send(:resolve_attachment_condition_metadata, item.id, condition)
        expect(condition['field_type']).to eq('no_value')
        expect(condition['column_name']).to be_nil
      end

      it 'should return when requested item is blank' do
        item = create_service_item(Account.current.catalog_categories.last.id)
        item.fields = [get_field({type: :custom_attachment, max_attachment_limit: 3})]
        item.save!
        attachment_field = item.flat_fields.detect(&:attachment_field?)
        condition = { 'name' => attachment_field.name, 'operator' => 'is_empty', 'field_type' => 'no_value', 'evaluate_on' => 'service_request' }
        @helper_object.safe_send(:resolve_attachment_condition_metadata, item.id, condition)
        expect(condition['field_type']).to eq('no_value')
        expect(condition['column_name']).to be_nil
      end

      it 'should return when operator is not supported' do
        item = create_service_item(Account.current.catalog_categories.last.id)
        item.fields = [get_field({type: :custom_attachment, max_attachment_limit: 3})]
        item.save!
        create_catalog_requested_item(@attachment_service_request.id, item.id, 1)
        attachment_field = item.flat_fields.detect(&:attachment_field?)
        condition = { 'name' => attachment_field.name, 'operator' => 'is', 'field_type' => 'no_value', 'evaluate_on' => 'service_request' }
        @helper_object.safe_send(:resolve_attachment_condition_metadata, item.id, condition)
        expect(condition['field_type']).to eq('no_value')
        expect(condition['column_name']).to be_nil
      end

      it 'should return when attachment field is not found' do
        item = create_service_item(Account.current.catalog_categories.last.id)
        item.fields = [get_field({type: :custom_attachment, max_attachment_limit: 3})]
        item.save!
        create_catalog_requested_item(@attachment_service_request.id, item.id, 1)
        condition = { 'name' => "#{Faker::Lorem.word}", 'operator' => 'is_empty', 'field_type' => 'no_value', 'evaluate_on' => 'service_request' }
        @helper_object.safe_send(:resolve_attachment_condition_metadata, item.id, condition)
        expect(condition['field_type']).to eq('no_value')
        expect(condition['column_name']).to be_nil
      end
    end
  end
  def test_br(cond_data, action_data)
    rule_data = {'action_data': {'action': action_data}, 'condition_data': cond_data}
    business_rule = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule_data, flags: 0)
    business_rule.save(validate: false)
    business_rule
  end
end
