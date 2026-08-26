# frozen_string_literal: true

require 'spec_helper'

describe WorkflowNodes::Action::SendApprovalMail::Validator, type: :unit do
  let(:klass) { WorkflowNodes::Action::SendApprovalMail::Validator }

  before_all do
    Account.current.enable_er_wf_approval_group_ui_migration!
  end

  it 'should validate approval type param' do
    params = valid_params
    params[:approval_type] = '6'
    obj = klass.new(params)
    expect(obj.validate).to eq(false)
    expect(obj.errors.errors.first.message).to eq('must be one of [1, 2, 3, 4, 5]')
    expect(WorkflowNodes::Action::BaseValidator.new(params).skip_validation?).to be_eql(false)
  end

  it 'should validate special handle sandbox cases' do
    params = valid_params
    params[:from_sandbox] = true
    params[:value] = []
    obj = klass.new(params)
    expect(obj.from_sandbox).to eq(true)
    expect(params[:from_sandbox]).to be_nil
    expect(obj.validate).to eq(true)
  end

  context 'Value validation' do
    it 'should not allow nil in values' do
      params = valid_params
      params[:value] << { type: 'const_users', value: nil }
      obj = klass.new(params)
      expect(obj.validate).to eq(false)
      expect(obj.errors.errors.first.message).to eq("Value can't be nil, 'const_users' at index 8")
    end

    it 'value should be an Array and cannot be empty' do
      params = valid_params
      params[:value] = []
      obj = klass.new(params)
      expect(obj.validate).to eq(false)
      expect(obj.errors.errors.first.message).to eq("value must be an Array with values")

      params[:value] = 'test'
      obj = klass.new(params)
      expect(obj.validate).to eq(false)
      expect(obj.errors.errors.first.message).to eq("value must be an Array with values")
    end

    it 'value should be array of hashes' do
      params = valid_params
      params[:value] << ['test']
      obj = klass.new(params)
      expect(obj.validate).to eq(false)
      expect(obj.errors.errors.first.message).to eq("Entry at index 8 must be a Hash")
    end

    it 'value should not support invalid keys' do
      params = valid_params
      params[:value] << { type: 'invalid_key', value: 0 }
      obj = klass.new(params)
      expect(obj.validate).to eq(false)
      expect(obj.errors.errors.first.message).to eq("Invalid type 'invalid_key' at index 8")
    end

    it 'should validate const_users and user_data' do
      params = valid_params
      params[:value] << { type: 'const_users', value: 5 }
      params[:value] << { type: 'user_data', value: 'test' }
      params[:value] << { type: 'cab_agents', value: 0 }
      obj = klass.new(params)
      expect(obj.validate).to eq(false)
      expect(obj.errors.count).to eq(3)
      expect(obj.errors.errors.first.message).to eq("Invalid const_users value at index 8. Must be <= 0")
      expect(obj.errors.errors.second.message).to eq("Invalid user_data value at index 9. Must be a numeric and a positive integer")
      expect(obj.errors.errors.last.message).to eq("Invalid cab_agents value at index 10. Must be a numeric and a positive integer")
    end
  end

  context 'Meta Validation' do
    it 'Meta should be a Hash' do
      params = valid_params
      params[:meta] = []
      obj = klass.new(params)
      expect(obj.validate).to eq(false)
      expect(obj.errors.errors.first.message).to eq("meta must be a Hash")
      expect(obj.errors.count).to eq(1)
    end

    it 'Meta should not not support unpermitted keys' do
      params = valid_params
      params[:meta][:invalid_key] = 'test'
      obj = klass.new(params)
      expect(obj.validate).to eq(false)
      expect(obj.errors.errors.first.message).to eq("Invalid meta keys: invalid_key")
      expect(obj.errors.count).to eq(1)
    end
  end

  def valid_params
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
            value: 'approver',
            name: 'R1.Approver',
            parent: 'reader'
          }
        }
      },
      lookup_data:{
        lf_change_lookup_970000108:{
          name: 'Change Field.Change lookup',
            value: 'lf_change_lookup_970000108'
        }
      }
     }
    }
  end
end
