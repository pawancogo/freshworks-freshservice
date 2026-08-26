# frozen_string_literal: true
require 'spec_helper'

describe Va::Handlers::ListArray do
  include Catalog::ItemHelper

  def build_handler(item_id, subconditions)
    condition = RuleEngine::Condition.new(name: 'requested_catalog_items', operator: 'includes_any', value: [item_id])
    described_class.new(condition, { subconditions: subconditions })
  end

  def create_field_attachment(requested_item, column_name)
    attachment = FactoryBot.build(
      :helpdesk_attachment,
      account_id: Account.current.id,
      attachable_type: 'Catalog::RequestedItem',
      attachable_id: requested_item.id,
      parent_type: column_name,
      content: fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    )
    attachment.skip_virus_detection = true
    attachment.save!
    attachment
  end

  context 'attachment presence checks in subconditions' do
    before(:each) do
      @item = create_service_item(Account.current.catalog_categories.last.id)
      @item.fields = [get_field({ type: :custom_attachment, max_attachment_limit: 3 })]
      @item.save!
      @service_request = create_service_request
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      @attachment_field = @item.flat_fields.detect(&:attachment_field?)
      @eval_on_val = @item.id.to_s
    end

    it 'returns false when attachment condition does not match' do
      subconditions = {
        @eval_on_val => [{
          field_type: 'custom_attachment',
          operator: 'is_not_empty',
          column_name: @attachment_field.column_name
        }]
      }
      handler = build_handler(@item.id, subconditions)
      expect(handler.safe_send(:eval_all_conditions, @eval_on_val, @requested_item)).to eq(false)
    end

    it 'returns true and skips generic branch when attachment condition matches' do
      create_field_attachment(@requested_item, @attachment_field.column_name)
      subconditions = {
        @eval_on_val => [{
          field_type: 'custom_attachment',
          operator: 'is_not_empty',
          column_name: @attachment_field.column_name
        }]
      }
      handler = build_handler(@item.id, subconditions)
      expect(handler.safe_send(:eval_all_conditions, @eval_on_val, @requested_item)).to eq(true)
    end

    it 'evaluates non attachment subcondition via generic flow' do
      subconditions = {
        @eval_on_val => [{
          field_type: 'custom_number',
          name: 'quantity',
          operator: 'is',
          value: @requested_item.quantity.to_s
        }]
      }
      handler = build_handler(@item.id, subconditions)
      expect(handler.safe_send(:eval_all_conditions, @eval_on_val, @requested_item)).to eq(true)
    end
  end

  context 'attachment helper methods' do
    it 'identifies attachment presence condition by field type' do
      condition = { field_type: 'custom_attachment', operator: 'is_empty' }
      non_attachment_condition = { field_type: 'custom_text', operator: 'is_empty' }
      handler = build_handler(1, {})
      expect(handler.safe_send(:attachment_presence_condition?, condition)).to eq(true)
      expect(handler.safe_send(:attachment_presence_condition?, non_attachment_condition)).to eq(false)
    end

    it 'returns false when evaluate_on does not support field_attachments' do
      condition = { field_type: 'custom_attachment', operator: 'is_empty', column_name: 'attachment_ri_01' }
      handler = build_handler(1, {})
      expect(handler.safe_send(:matches_attachment_presence_condition?, condition, Object.new)).to eq(false)
    end

    it 'returns false when column_name is blank' do
      item = create_service_item(Account.current.catalog_categories.last.id)
      item.fields = [get_field({ type: :custom_attachment, max_attachment_limit: 3 })]
      item.save!
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
      condition = { field_type: 'custom_attachment', operator: 'is_empty', column_name: '' }
      handler = build_handler(item.id, {})
      expect(handler.safe_send(:matches_attachment_presence_condition?, condition, requested_item)).to eq(false)
    end

    it "returns true for is_empty when attachments are not present" do
      item = create_service_item(Account.current.catalog_categories.last.id)
      item.fields = [get_field({ type: :custom_attachment, max_attachment_limit: 3 })]
      item.save!
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
      attachment_field = item.flat_fields.detect(&:attachment_field?)
      condition = { field_type: 'custom_attachment', operator: 'is_empty', column_name: attachment_field.column_name }
      handler = build_handler(item.id, {})
      expect(handler.safe_send(:matches_attachment_presence_condition?, condition, requested_item)).to eq(true)
    end
  end

  context 'when column_name is missing (resolved at runtime via resolve_attachment_column_name)' do
    before(:each) do
      @item = create_service_item(Account.current.catalog_categories.last.id)
      @item.fields = [get_field({ type: :custom_attachment, max_attachment_limit: 3 })]
      @item.save!
      @service_request = create_service_request
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      @attachment_field = @item.flat_fields.detect(&:attachment_field?)
      @eval_on_val = @item.id.to_s
    end

    it 'resolves column_name from condition name and returns true for is_empty when no attachments' do
      subconditions = {
        @eval_on_val => [{
          field_type: FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE,
          name: @attachment_field.name,
          operator: 'is_empty'
        }]
      }
      handler = build_handler(@item.id, subconditions)
      expect(handler.safe_send(:eval_all_conditions, @eval_on_val, @requested_item)).to eq(true)
    end

    it 'resolves column_name and returns true for is_not_empty when attachments are present' do
      create_field_attachment(@requested_item, @attachment_field.column_name)
      subconditions = {
        @eval_on_val => [{
          field_type: FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE,
          name: @attachment_field.name,
          operator: 'is_not_empty'
        }]
      }
      handler = build_handler(@item.id, subconditions)
      expect(handler.safe_send(:eval_all_conditions, @eval_on_val, @requested_item)).to eq(true)
    end

    it 'matches_attachment_presence_condition resolves column_name when missing and evaluates is_empty' do
      condition = {
        field_type: FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE,
        name: @attachment_field.name,
        operator: 'is_empty'
      }
      handler = build_handler(@item.id, {})
      expect(handler.safe_send(:matches_attachment_presence_condition?, condition, @requested_item)).to eq(true)
    end

    it 'matches_attachment_presence_condition resolves column_name when missing and evaluates is_not_empty' do
      create_field_attachment(@requested_item, @attachment_field.column_name)
      condition = {
        field_type: FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE,
        name: @attachment_field.name,
        operator: 'is_not_empty'
      }
      handler = build_handler(@item.id, {})
      expect(handler.safe_send(:matches_attachment_presence_condition?, condition, @requested_item)).to eq(true)
    end
  end

  context 'resolve_attachment_column_name' do
    it 'returns column_name when condition has name and requested_item has attachment field' do
      item = create_service_item(Account.current.catalog_categories.last.id)
      item.fields = [get_field({ type: :custom_attachment, max_attachment_limit: 3 })]
      item.save!
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
      attachment_field = item.flat_fields.detect(&:attachment_field?)
      condition = { name: attachment_field.name }
      handler = build_handler(item.id, {})
      expect(handler.safe_send(:resolve_attachment_column_name, condition, requested_item)).to eq(attachment_field.column_name)
    end

    it 'returns nil when condition name is blank' do
      item = create_service_item(Account.current.catalog_categories.last.id)
      item.save!
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
      handler = build_handler(item.id, {})
      expect(handler.safe_send(:resolve_attachment_column_name, { name: '' }, requested_item)).to be_nil
    end

    it 'returns nil when evaluate_on does not respond to item' do
      condition = { name: 'some_field' }
      handler = build_handler(1, {})
      expect(handler.safe_send(:resolve_attachment_column_name, condition, Object.new)).to be_nil
    end

    it 'returns nil when item does not respond to flat_fields' do
      condition = { name: 'some_field' }
      item_without_flat_fields = Object.new
      evaluate_on = double('evaluate_on', item: item_without_flat_fields)
      handler = build_handler(1, {})
      expect(handler.safe_send(:resolve_attachment_column_name, condition, evaluate_on)).to be_nil
    end

    it 'returns nil when field is not an attachment field' do
      item = create_service_item(Account.current.catalog_categories.last.id)
      item.fields = [get_field({ type: :custom_text })]
      item.save!
      service_request = create_service_request
      requested_item = create_catalog_requested_item(service_request.id, item.id, 1)
      text_field = item.flat_fields.first
      condition = { name: text_field.name }
      handler = build_handler(item.id, {})
      expect(handler.safe_send(:resolve_attachment_column_name, condition, requested_item)).to be_nil
    end
  end

  context 'build_fields_by_name' do
    it 'returns hash of field name to field' do
      item = create_service_item(Account.current.catalog_categories.last.id)
      item.fields = [get_field({ type: :custom_text }), get_field({ type: :custom_attachment, max_attachment_limit: 1 })]
      item.save!
      handler = build_handler(item.id, {})
      result = handler.safe_send(:build_fields_by_name, item.flat_fields)
      expect(result).to be_a(Hash)
      item.flat_fields.each do |field|
        expect(result[field.name.to_s]).to eq(field)
      end
    end
  end
end
