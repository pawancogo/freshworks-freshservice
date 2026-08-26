# frozen_string_literal: true
require 'spec_helper'
load 'support/audit_log/relationship_type_helper.rb'

describe AuditLog::Transformers::RelationshipType do
  let(:klass) { AuditLog::Transformers::RelationshipType }
  let(:module_name) { I18n.t('js_translations.audit_logs.transformer.object_type.cmdb_relationshiptype') }

  describe '#Relationship type create case' do
    it 'humanizes the create of a relationship type' do
      hypertrail_response = mock_rel_type_hypertail_response_create
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_rt_create_response(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the create of a relationship type without description' do
      hypertrail_response = mock_rel_type_hypertail_response_create
      hypertrail_response[:data][:content][:changes].delete(:description)
      hypertrail_response[:data][:content][:properties].delete(:description)
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_rt_create_response(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end
  end

  describe '#Relationship type update case' do

    it 'humanizes the single update of description field' do
      hypertrail_response = mock_rel_type_hypertail_response_update
      keys = hypertrail_response[:data][:content][:changes].keys
      keys.each do |field|
        next if field == :description
        hypertrail_response[:data][:content][:changes].delete(field)
      end
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_rt_update_response(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'humanizes the single update of impact direction field' do
      hypertrail_response = mock_rel_type_hypertail_response_update
      hypertrail_response[:data][:content][:changes] = { additional_info: ['{\'upstream_impact\':false}', '{\'upstream_impact\':true}'] }
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = expected_rt_update_response(module_name, hypertrail_response)
      expect(transformed).to eq(expected_output)
    end

    it 'should not transform if there are no changes' do
      hypertrail_response = mock_rel_type_hypertail_response_update
      hypertrail_response[:data][:content][:changes] = {}
      transformed = klass.new(hypertrail_response[:data], {}).transform
      expect(transformed).to be_nil
    end
  end

  describe '#Relationship type destroy case' do
    it 'humanizes the destroy of a relationship type' do
      hypertrail_response = mock_rel_type_hypertrail_response_destroy
      transformed = klass.new(hypertrail_response[:data], {}).transform[:changes]
      expected_output = [[I18n.t('audit_log.jolt_common.description.deletion', module_name: module_name, name: hypertrail_response[:data][:content][:properties][:upstream_relation])]]
      expect(transformed).to eq(expected_output)
    end
  end
end
