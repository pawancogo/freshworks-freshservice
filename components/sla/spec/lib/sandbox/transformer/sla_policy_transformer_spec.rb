# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Sandbox::Transformer::SlaPolicyTransformer do
  include TicketHelper
  include SlaPoliciesHelper
  include WorkspaceHelper

  before_all do
    ActsAsTenant.current_tenant = @account
    @account.ticket_fields.all_custom_fields.destroy_all
    @transformer = Sandbox::Transformer::SlaPolicyTransformer.new
    @set_value = @transformer.instance_variable_set(:@import_mapper_info, { Sandbox::ModelConstants::CATALOG_ITEM_MODEL.to_sym => { 202 => { 'name' => 'Adobe indesign.req-sc', 'value' => 'cf_req_sc_280000000020' }}, Sandbox::ModelConstants::USER_MODEL.to_sym => ['0'], Sandbox::ModelConstants::REQ_GROUP_MODEL.to_sym => ['0'], Sandbox::ModelConstants::GROUP_MODEL.to_sym => { 5 => '5' }, Sandbox::ModelConstants::ITIL_DEPARTMENT_MODEL.to_sym => { 1 => '1' } , Sandbox::ModelConstants::BUSINESS_OBJECT_MODEL.to_sym => {'asset_fields' => 'asset_fields'}, 'Cmdb::Location': {56 => '56'}, Sandbox::ModelConstants::CATALOG_ITEM_MODEL.to_sym => {201 => '201', 182 => '182'}, Sandbox::ModelConstants::TICKET_STATUS_MODEL.to_sym => {2 => '2', 3 => '3'}, Sandbox::ModelConstants::CMDB_CI_TYPE_MODEL.to_sym => {0 => 0}, Sandbox::ModelConstants::CATALOG_ITEM_MODEL.to_sym => {33 => '33'}, Sandbox::ModelConstants::ITIL_CREDENTIAL_MODEL.to_sym => {1 => 3}})
    @transformer.instance_variable_set(:@mod, Helpdesk::Ticket)
    @transformer.instance_variable_set(:@field_transform_mapper, {})
    @transformer.instance_variable_set(:@pl_display_id_mapper, { Sandbox::ModelConstants::HELPDESK_PL_MODEL.to_sym => ['11'] })
    @transformer.instance_variable_set(:@bo_record_display_id_mapper, { 1 => { 1000001 => 1, 1000002 => 2 } })
  end

  it 'should tranform workflow node action data for ticket' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    hash_data = sla_policy.serializable_hash
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_pre_creation_data(hash_data.symbolize_keys)
  end

  it 'should transform_data' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    @import_mapper_info = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    hash_data = sla_policy.serializable_hash
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_data(hash_data.deep_symbolize_keys, @import_mapper_info)
  end

  it 'should transform_data - with escalation details - user' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    @import_mapper_info = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    @import_mapper_info[:User] = {@agent.id => @agent.id}
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    hash_data = sla_policy.serializable_hash
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_data(hash_data.deep_symbolize_keys, @import_mapper_info)
  end

  it 'should transform_data - with escalation details - group' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    @import_mapper_info = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    @import_mapper_info[:Group] = {"#{@agent.id}" => "#{@agent.id}"}
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    hash_data = sla_policy.serializable_hash
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_data(hash_data.deep_symbolize_keys, @import_mapper_info)
  end

  it 'should transform_data - with escalation details - user and group' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    @import_mapper_info = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    @import_mapper_info[:User] = {@agent.id => @agent.id}
    @import_mapper_info[:Group] = {"#{@agent.id}" => "#{@agent.id}"}
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    hash_data = sla_policy.serializable_hash
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_data(hash_data.deep_symbolize_keys, @import_mapper_info)
  end

  it 'should transform_data - with escalation details - without ag_list and agent_id ' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    @import_mapper_info = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    @import_mapper_info[:User] = {@agent.id => @agent.id}
    @import_mapper_info[:Group] = {"#{@agent.id}" => "#{@agent.id}"}
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    sla_policy.escalations = {'response' => {'1' => {time: '900'}}, 'resolution' => {'1' => {time: '900'}}}
    hash_data = sla_policy.serializable_hash
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_data(hash_data.deep_symbolize_keys, @import_mapper_info)
  end

  it 'should transform_data - no cond_v2' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    @import_mapper_info = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    @import_mapper_info[:User] = {@agent.id => @agent.id}
    @import_mapper_info[:Group] = {"#{@agent.id}" => "#{@agent.id}"}
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    sla_policy.escalations = {'response' => {'1' => {time: '900'}}, 'resolution' => {'1' => {time: '900'}}}
    hash_data = sla_policy.serializable_hash
    hash_data['conditions'] = {"#{lkp_field.prefered_ff_col}" => 'Helpdesk::Ticket'}
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_data(hash_data.deep_symbolize_keys, @import_mapper_info)
  end

  it 'should transform_data - no cond_v2 - with group_id' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    @import_mapper_info = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    @import_mapper_info[:User] = {@agent.id => @agent.id}
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    sla_policy.escalations = {'response' => {'1' => {time: '900'}}, 'resolution' => {'1' => {time: '900'}}}
    hash_data = sla_policy.serializable_hash
    hash_data['conditions'] = {group_id:  [group_id]}
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_data(hash_data.deep_symbolize_keys, @import_mapper_info)
  end

  it 'should transform_data - no cond_v2 - ' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    @import_mapper_info = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    @import_mapper_info[:User] = {@agent.id => @agent.id}
    @import_mapper_info[:Group] = {group_id => group_id}
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    sla_policy.escalations = {'response' => {'1' => {time: '900'}}, 'resolution' => {'1' => {time: '900'}}}
    hash_data = sla_policy.serializable_hash
    hash_data['conditions'] = {group_id:  [group_id]}
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_data(hash_data.deep_symbolize_keys, @import_mapper_info)
  end

  it 'should transform_data without conditions' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    sla_policy.conditions = {}
    hash_data = sla_policy.serializable_hash
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_data(hash_data.symbolize_keys, {})
  end

  it 'should transform_data without escalations' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    cond_data = {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]}
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id, datatype: {ticket_type: 'text'}, conditions: cond_data, escalations: nil)
    sla_policy.save(validate: false)
    details = {'4' => {level: 'urgent'}, '3' => {level: 'high'}, '2' => {level: 'medium'}, '1' => {level: 'low'}}
    details.each_pair do |k, v|
      sla_details = FactoryBot.build(:sla_details, name: "SLA for #{v[:level]} priority", priority: "#{k}", response_time: '900', resolution_time: '900', account_id: @account.id, override_bhrs: 'false', escalation_enabled: '1', sla_policy_id: sla_policy.id)
      sla_details.save(validate: false)
    end
    sla_policy.reload
    hash_data = sla_policy.serializable_hash
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_data(hash_data.symbolize_keys, {})
  end

  it 'should transform_rs_data' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    hash_data = sla_policy.serializable_hash
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    @transformer.transform_rs_data(sla_policy, {})
  end

  it 'should transform_rs_data without escalations' do
    user_id = Account.current.users.sample.id
    group_id = Account.current.groups.sample.id
    lkp_field = create_ticket_lookup_field
    sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [user_id], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[lkp_field.data_source].to_s, 'evaluate_on' => 'ticket'}, {'name' => 'group_id', 'operator' => 'is', 'value' => group_id, 'evaluate_on' => 'ticket'}, {'name' => 'sub_category', 'operator' => 'is', 'value' => 'Computer', 'evaluate_on' => 'ticket'}]})
    hash_data = sla_policy.serializable_hash
    @transformer.instance_variable_set(:@id, hash_data['id'])
    @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
    @set_value.merge!({Sandbox::ModelConstants::USER_MODEL.to_sym => {user_id => 3}, Sandbox::ModelConstants::GROUP_MODEL.to_sym => { group_id => 10} })
    sla_policy.escalations = {}
    @transformer.transform_rs_data(sla_policy, {})
  end

  # it 'should tranform workflow node action data for ticket with bo lookup fields' do
  #   allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
  #   lkp_field = create_ticket_lookup_field({ data_source: "bo_1", bo_id: 1 })
  #   dummy_field = create_ticket_lookup_field({ data_source: "bo_2", bo_id: 2 })
  #   sla_policy = create_v2_sla_policy(@agent, {'all': [{'name' => lkp_field.prefered_ff_col , 'operator' => 'includes', 'value' => [1000001], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => "bo_1", 'evaluate_on' => 'ticket' },
  #                                                       {'name' => dummy_field.prefered_ff_col , 'operator' => 'includes', 'value' => [1000002], 'getter' => 'lookup_fields', 'field_type' => lkp_field.field_type, 'data_source' => "bo_2", 'evaluate_on' => 'ticket' }]})
  #   hash_data = sla_policy.serializable_hash
  #   @transformer.instance_variable_set(:@id, hash_data['id'])
  #   @transformer.instance_variable_set(:@operation, Sandbox::Constants::OPERATION_ADDED)
  #   @set_value.merge!({ Sandbox::ModelConstants::BUSINESS_OBJECT_MODEL_SYM => { 1 => 1 }})
  #   result = @transformer.transform_pre_creation_data(hash_data.symbolize_keys)
  #   expect(result[:conditions][:all][0][:value]).to be_eql(['1'])
  #   lkp_field.destroy
  #   dummy_field.destroy
  # end
end
