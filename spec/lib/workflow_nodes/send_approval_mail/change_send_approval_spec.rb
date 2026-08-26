# frozen_string_literal: true

require 'spec_helper'

describe WorkflowNodes::Action::SendApprovalMail::ChangeSendApproval, type: :unit do
  include Itil::ChangeHelper

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
  end

  it 'should resolve params with all types for fields in it - Change' do
    change, params = get_params_with_only_v2
    change_object = WorkflowNodes::Action::SendApprovalMail::ChangeSendApproval.new(params.deep_symbolize_keys!, change)
    res = change_object.collect_approver_data
    expect([-10, -3, 0, @agent.id, 57, 84, 777].sort).to be_eql(res.sort)
  end

  it 'should resolve params valid cabs and agent' do
    change, params = get_params_with_only_v2
    ag = Account.current.agent_groups.first
    params[:meta] = {}
    params[:meta][:cab_data] = [ag.group_id]
    params[:value] = [{ type: 'cab_agents', value: ag.user_id }]
    change_object = WorkflowNodes::Action::SendApprovalMail::ChangeSendApproval.new(params.deep_symbolize_keys!, change)
    res = change_object.collect_approver_data
    expect(res.first).to be_eql(ag.user_id)
  end

  it 'should resolve params deleted cabs and agent' do
    change, params = get_params_with_only_v2
    ag = Account.current.agent_groups.first
    params[:meta] = {}
    params[:meta][:cab_data] = [ag.group_id]
    params[:value] = [{ type: 'cab_agents', value: 100000 }]
    change_object = WorkflowNodes::Action::SendApprovalMail::ChangeSendApproval.new(params.deep_symbolize_keys!, change)
    res = change_object.collect_approver_data
    expect(res).to be_eql([])
  end

  it 'should handle exception for invalid keys' do
    change, params = get_params_with_only_v2
    ag = Account.current.agent_groups.first
    params[:meta] = {}
    params[:meta][:cab_data] = [ag.group_id]
    params[:value] = [{ type: 'invalid_key', value: 100000 }]
    begin
      WorkflowNodes::Action::SendApprovalMail::ChangeSendApproval.new(params.deep_symbolize_keys!, change)
    rescue RuntimeError => e
      expect(e.message).to be_eql('Unknown type: invalid_key')
    end

    params[:value] = [{ type: 'cab_agents', value: 100000 }]
    change_object = WorkflowNodes::Action::SendApprovalMail::ChangeSendApproval.new(params.deep_symbolize_keys!, change)
    begin
      change_object.safe_send(:fetch_values, 'invalid_keys', 2)
    rescue RuntimeError => e
      expect(e.message).to be_eql('Invalid type')
    end

    allow(change_object).to receive(:fetch_values).and_raise(StandardError)
    change_object.collect_approver_data rescue false
  end

  it 'should resolve params from service' do
    change, params = get_params_with_only_v2
    va_action = RuleEngine::Action.new(params)
    obj = Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: change, va_action: va_action, act_hash: params)
    expect(obj.send_approval_mail).to be_nil
  end

  context 'InstanceManagement Cases' do
    before_all do
      @params = get_new_format_with_v1
    end

    it 'should export and import data with v1 and v2 formats' do
      params = @params.deep_dup
      obj = ChangeEventWorkflowTransformer.new
      const_users = [0, -3, -10]
      transformed_params = obj.transform_send_approval_mail(params.deep_dup)

      # assert values
      transformed_params[:value].each do |value|
        case value[:type]
        when 'const_users'
          expect(const_users.include?(value[:value])).to be_eql(true)
        when 'readers'
          expect(value[:value]).to be_eql('R1.approver')
        when 'cab_agents', 'user_data'
          expect(value[:value]).to be_eql(@agent.entity_api_name)
        when 'lookup_data'
          expect([@field.entity_api_name, 'lf_change_lookup_970000108'].include?(value[:value])).to be_eql(true)
        else
          false
        end
      end

      # assert Meta
      expect(transformed_params[:meta][:cab_data]).to be_eql(Account.current.cabs.map(&:api_name))
      expect(transformed_params[:meta][:lookup_data].keys.map(&:to_s)).to be_eql(['lf_change_lookup_970000108', @field.entity_api_name])

      # assert V1
      expect(transformed_params.dig('V1', :value, :user_data).last).to be_eql(@agent.entity_api_name)
      expect(transformed_params.dig('V1', :value, :cab_agents).last).to be_eql(@agent.entity_api_name)
      expect(transformed_params.dig('V1', :value, :cab_data)).to be_eql(Account.current.cabs.map(&:api_name))
      expect(transformed_params.dig('V1', :lookup_data)).to be_eql(['lf_change_lookup_970000108', @field.entity_api_name])

      resolve_obj = InstanceManagement::Modules::ChangeEventWorkflowConfiguration.new
      resolve_obj.source_account_id = Account.current.id
      resolved_params = resolve_obj.resolve_send_approval_mail(transformed_params)
      resolved_params[:value].each do |value|
        case value[:type]
        when 'const_users'
          expect(const_users.include?(value[:value])).to be_eql(true)
        when 'readers'
          expect(value[:value]).to be_eql('R1.approver')
        when 'cab_agents', 'user_data'
          expect(value[:value]).to be_eql(@agent.id)
        when 'lookup_data'
          expect([@field.name, 'lf_change_lookup_970000108'].include?(value[:value])).to be_eql(true)
        else
          false
        end
      end

      expect(resolved_params[:meta][:cab_data].map(&:to_i)).to be_eql(Account.current.cabs.ids)
      expect(resolved_params[:meta][:lookup_data].keys.map(&:to_s)).to be_eql(['lf_change_lookup_970000108', @field.name])
      expect(resolved_params.dig('V1', :value, 'user_data').last.to_i).to be_eql(@agent.id)
      expect(resolved_params.dig('V1', :value, 'cab_agents').last.to_i).to be_eql(@agent.id)
      expect(resolved_params.dig('V1', :value, 'cab_data').map(&:to_i)).to be_eql(Account.current.cabs.ids)
      expect(resolved_params.dig('V1', :lookup_data)).to be_eql(['lf_change_lookup_970000108', @field.name])
    end

    it 'should collect copyable user list for both V1 and V2' do
      params = @params.deep_dup
      num = rand(0..777)
      params[:value] << { type: 'user_data', value: num }
      params[:V1] = params.delete('V1')
      obj = Object.new.extend(Sandbox::WfCopyableListsHelper)
      obj.instance_variable_set(:@copyable_lists, { users_list: [] })
      obj.send(:send_approval_meta, params)
      # copyable_data unions arrays, so duplicate user ids (e.g. num == @agent.id) collapse to one entry
      expect(obj.instance_variable_get(:@copyable_lists)[:users_list].sort).to be_eql([-10, -3, 0, @agent.id, num].uniq.sort)
    end

    it 'should collect copyable user list for only V2' do
      params = @params.deep_dup
      params.delete('V1')
      obj = Object.new.extend(Sandbox::WfCopyableListsHelper)
      obj.instance_variable_set(:@copyable_lists, { users_list: [] })
      obj.send(:send_approval_meta, params)
      expect(obj.instance_variable_get(:@copyable_lists)[:users_list].sort).to be_eql([-10, -3, 0, @agent.id])
    end
  end

  def get_params_with_only_v2
    Account.current.change_fields.custom_fields.destroy_all
    # destroy_all does not clear Account field memos / memcache; stale memoized_change_lookup_fields
    # count can make create_change_lookup_field compute a bad column_name so save fails and @field has no id.
    Account.current.clear_change_fields_from_cache
    Workspace.primary_workspace.make_current
    @field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents] })
    @field.reload
    expect(@field.api_name).to be_present
    @field.safe_send(:find_instance_configuration)
    change = create_change(custom_field: { "#{@field.name}": @agent.id })
    params = change_params
    params[:meta][:lookup_data][@field.name.to_sym] = {}
    params[:meta][:lookup_data][@field.name.to_sym] = { name: @field.label, value: @field.name }
    params[:value] << { type: 'lookup_data', value: @field.name }
    [change, params]
  end

  def get_new_format_with_v1
    _chn, params = get_params_with_only_v2
    params[:value].reject! { |val| val[:type].eql?('user_data') || val[:type].eql?('cab_agents') }
    params[:value] << { type: 'user_data', value: @agent.id }
    params[:value] << { type: 'cab_agents', value: @agent.id }
    params[:meta][:cab_data] = Account.current.agent_groups.where(user_id: @agent.id).map(&:group_id)
    params['V1'] = get_v1(params)
    params
  end

  def get_v1(params)
    v1_hash = params.deep_dup
    value_hash = {}
    v1_hash[:value].reject { |val| val[:type].eql?('lookup_data') }.map do |val|
      case val[:type]
      when 'readers'
        value_hash['readers'] = val[:value].split('.', 2)[1]
      when 'const_users', 'user_data'
        value_hash['user_data'] ||= []
        value_hash['user_data'] << val[:value]
      when 'cab_agents'
        value_hash['cab_agents'] ||= []
        value_hash['cab_agents'] << val[:value]
      else
        val[:value]
      end
    end
    v1_hash[:value] = value_hash

    v1_hash[:meta].each_key do |key|
      case key
      when :readers
        v1_hash[:meta][:readers].each do |_reader_id, field_meta|
          field_meta.each do |_field, meta|
            v1_hash[:readers] ||= []
            v1_hash[:readers] << meta
          end
        end
      when :lookup_data
        v1_hash[:lookup_data] = v1_hash[:meta][:lookup_data].keys.map(&:to_s)
      when :cab_data
        v1_hash[:value]['cab_data'] = v1_hash[:meta][:cab_data]
      end
    end
    v1_hash.delete(:meta)
    v1_hash
  end

  def change_params
    {
      name: 'send_approval_mail',
      approval_type: '2',
      group_name: 'Group 1',
      value:[
        { type: 'const_users', value: 0 },
        { type: 'const_users', value: -3 },
        { type: 'user_data', value: 84 },
        { type: 'user_data', value: 57 },
        { type: 'const_users', value: -10 },
        { type: 'cab_agents', value: '57' },
        { type: 'readers', value: 'R1.approver' },
        { type: 'lookup_data', value: 'lf_change_lookup_970000108' }
      ],
      meta:{
        cab_data: %w[123 124],
        readers:{
          R1:{
            approver:{
              id: 'R1',
              node_id: 60001,
              value: 777,
              name: 'R1.Approver',
              parent: 'reader'
            }
          }
        },
        lookup_data:{
          lf_change_lookup_970000108: {
            name: 'test',
            value: 'lf_change_lookup_970000108'
          }
        }
      }
    }
  end
end
