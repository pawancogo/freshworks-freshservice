# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/contract_type_helper.rb'

describe AuditLog::Transformers::ContractType do
  let(:klass) { AuditLog::Transformers::ContractType }
  let(:module_name) { I18n.t('js_translations.audit_logs.transformer.object_type.cmdb_contracttype') }

  describe '#ContractType create case' do
    it 'humanizes the create of a contract type' do
      hypertrail_response = mock_contract_type_hypertail_response_create
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_create_response(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the create of a contract type with approval as mandatory' do
      hypertrail_response = mock_contract_type_hypertail_response_create({approval_required: true})
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_create_response(module_name, hypertrail_response)
      expected_output << ["<strong>#{I18n.t('audit_log.jolt_common.label.cmdb_contracttype.approval_required')}</strong>"]
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the create of a contract type without description' do
      hypertrail_response = mock_contract_type_hypertail_response_create({approval_required: true})
      hypertrail_response[:data][:content][:properties].delete(:description)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_create_response(module_name, hypertrail_response)
      expected_output << ["<strong>#{I18n.t('audit_log.jolt_common.label.cmdb_contracttype.approval_required')}</strong>"]
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#ContractType update case' do

    it 'humanizes single field update' do
      hypertrail_response = mock_contract_type_hypertail_response_update
      hypertrail_response[:data][:content][:changes].delete(:description) # leaving only name and updated_at changes
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = [[I18n.t('audit_log.jolt_common.description.update',  field: 'name', previous_val: hypertrail_response[:data][:content][:changes][:name][0], new_val: hypertrail_response[:data][:content][:changes][:name][1])]]
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes single field update with description field' do
      hypertrail_response = mock_contract_type_hypertail_response_update
      hypertrail_response[:data][:content][:changes].delete(:name)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = [[I18n.t('audit_log.jolt_common.label.cmdb_contracttype.modify_large_fields',  attribute_name: I18n.t('audit_log.jolt_common.label.description') )]]
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes single field update for approval mandatory' do
      hypertrail_response = mock_contract_type_hypertail_response_update({ approval_required: true })
      %i(name description).each { |key| hypertrail_response[:data][:content][:changes].delete(key) }
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = [["<strong>#{I18n.t('audit_log.jolt_common.label.cmdb_contracttype.approval_required')}</strong>"]]
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes single field update for approval option' do
      hypertrail_response = mock_contract_type_hypertail_response_update({ approval_required: false })
      %i(name description).each { |key| hypertrail_response[:data][:content][:changes].delete(key) }
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = [["<strong>#{I18n.t('audit_log.jolt_common.label.cmdb_contracttype.approval_not_required')}</strong>"]]
      expect(transformed).to eq(expected_output)
    end

  end

  describe '#ContractType destroy case' do
    it 'humanizes the destroy of a contract type' do
      hypertrail_response = mock_contract_type_hypertail_response_destroy
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = [[I18n.t('audit_log.jolt_common.description.deletion',  module_name: module_name, name: hypertrail_response[:data][:content][:properties][:name] )]]
      expect(transformed).to eq(expected_output)
    end
  end
end
