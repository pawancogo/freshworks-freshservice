# frozen_string_literal: true
require 'rails_helper'

RSpec.describe CustomWorkspaceFilter, type: :model do
  let(:account) { double('Account', id: 1) }
  let(:user) { double('User', id: 1, agent_groups: double(:groups), user_workspaces_exclude_global: []) }
  let(:accessible) { Admin::UserAccess.new(account_id: account.id, group_id: 1, user_id: 1) }
  let(:filter) { described_class.new({ model_class_name: 'CustomWorkspaceFilter', account_id: account.id, name: 'Test Filter', workspace_id: 101 }) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Admin::UserAccess).to receive(:new).and_return(accessible)
    allow(filter).to receive(:visibility).and_return({ group_id: 1 })
    allow(filter).to receive(:save).and_return(true)
    filter.accessibles << accessible
  end

  describe '#create_accessible' do
    it 'creates accessible with merged visibility and saves' do
      expect(Admin::UserAccess).to receive(:new).with(hash_including(account_id: account.id, group_id: 1)).and_return(accessible)
      expect(filter).to receive(:save)
      filter.create_accessible
    end
  end

  describe '#save_accessible' do
    context 'when visibility is present' do
      it 'updates accessible with visibility' do
        expect(accessible).to receive(:update).with({ group_id: 1 })
        filter.save_accessible
      end
    end

    context 'when visibility is not present' do
      before { allow(filter).to receive(:visibility).and_return(nil) }
      it 'does not update accessible' do
        expect(accessible).not_to receive(:update)
        filter.save_accessible
      end
    end
  end

  describe '.default_visible_filters' do
    it 'returns the default visible filters' do
      expect(described_class.default_visible_filters).to eq(%w(all active inactive))
    end
  end

  describe '.default_and_featured_views' do
    it 'returns default and featured views as hashes' do
      expect(described_class.default_and_featured_views).to all(include(:id, :name, :default))
    end
  end

  describe '#has_permission?' do
    it 'returns true if accessible.all_agents?' do
      allow(accessible).to receive(:all_agents?).and_return(true)
      expect(filter.permission?(user)).to be true
    end

    it 'returns true if accessible.only_me? and user id matches' do
      allow(accessible).to receive(:all_agents?).and_return(false)
      allow(accessible).to receive(:only_me?).and_return(true)
      expect(filter.permission?(user)).to be true
    end

    it 'returns true if group_agents? and user is in group' do
      allow(accessible).to receive(:group_agents?).and_return(true)
      group = double('Group')
      allow(user.agent_groups).to receive(:find_by).with(group_id: accessible.group_id).and_return(group)
      expect(filter.permission?(user)).to be true
    end

    it 'returns true if workspace_agents? and user has workspace' do
      allow(accessible).to receive(:workspace_agents?).and_return(true)
      workspace = double('Workspace', display_id: filter.workspace_id)
      allow(user).to receive(:user_workspaces_exclude_global).with(:view_workspace).and_return([workspace])
      expect(filter.permission?(user)).to be true
    end

    it 'returns false if no permission' do
      expect(filter.permission?(user)).to be false
    end
  end

  describe '.get_query_hash' do
    it 'returns the default filter for a given name' do
      expect(described_class.get_query_hash('all')).to eq(described_class.default_filter['all'])
    end
  end

  describe '.default_filter' do
    it 'returns the default filters hash' do
      expect(described_class.default_filter).to be_a(Hash)
    end
  end

  describe '#deserialize_from_params' do
    let(:params) do
      {
        wf_key: 'test_key',
        wf_model: 'TestModel',
        wf_per_page: 50,
        page: 2,
        without_pagination: true,
        select_fields: %w[name email],
        html_format: true,
        select_only: true,
        group_by: 'status',
        raw_query: 'query',
        pagy: true,
        custom_sort: 'priority',
        wf_order_type: 'created_at',
        wf_order: 'desc',
        wf_id: '42',
        filter_name: 'active',
        wf_export_fields: 'id,name',
        data_hash: [{ 'condition' => 'state', 'operator' => 'is_in', 'value' => '1' }]
      }
    end

    before do
      stub_const('ApiWorkspaceConstants::SORT_ORDER_FIELDS', [%w[created_at ASC], %w[name DESC]])
      allow(Account).to receive(:current).and_return(account)
      allow(filter).to receive(:default_per_page).and_return(25)
      allow(filter).to receive(:default_order).and_return('created_at')
      allow(filter).to receive(:default_order_type).and_return('asc')
      allow(described_class).to receive(:default_filter).and_return(described_class.default_filter)
    end

    it 'sets all expected attributes from params' do
      result = filter.deserialize_from_params(params)
      expect(result).to eq(filter)
      expect(filter.instance_variable_get(:@key)).to eq('test_key')
      expect(filter.model_class_name).to eq('TestModel')
      expect(filter.instance_variable_get(:@per_page)).to eq(50)
      expect(filter.instance_variable_get(:@page)).to eq(2)
      expect(filter.instance_variable_get(:@without_pagination)).to be true
      expect(filter.instance_variable_get(:@filter_fields_to_select)).to eq(%w[name email])
      expect(filter.instance_variable_get(:@html_format)).to be true
      expect(filter.instance_variable_get(:@select_only)).to be true
      expect(filter.instance_variable_get(:@group_by)).to eq('status')
      expect(filter.instance_variable_get(:@raw_query)).to eq('query')
      expect(filter.instance_variable_get(:@using_pagy)).to be true
      expect(filter.instance_variable_get(:@custom_sort)).to eq('priority')
      expect(filter.instance_variable_get(:@order_type)).to eq('created_at')
      expect(filter.instance_variable_get(:@order)).to eq('desc')
      expect(filter.id).to eq(42)
      expect(filter.name).to eq('active')
      expect(filter.instance_variable_get(:@fields)).to eq([:id, :name])
      expect(filter.query_hash).to eq([{ 'condition' => 'state', 'operator' => 'is_in', 'value' => '1' }])
    end

    it 'uses default order_type if invalid' do
      params[:wf_order_type] = 'invalid'
      filter.deserialize_from_params(params)
      expect(filter.instance_variable_get(:@order_type)).to eq('asc')
    end

    it 'uses default order if wf_order is nil' do
      params[:wf_order_type] = nil
      filter.deserialize_from_params(params)
      expect(filter.instance_variable_get(:@order)).to eq('desc')
    end

    it 'handles data_hash decoding from JSON string' do
      json_str = '[{"condition":"state","operator":"is_in","value":"1"}]'
      filter.deserialize_from_params({ data_hash: json_str })
      expect(filter.query_hash).to eq([{ 'condition' => 'state', 'operator' => 'is_in', 'value' => '1' }])
    end

    it 'uses default_filter when data_hash is blank' do
      params[:data_hash] = nil
      filter.deserialize_from_params(params)
      expect(filter.query_hash).to eq([{'condition' => 'state', 'operator' => 'is_in', 'value' => '0,1,3', 'type' => 'default'}])
    end
  end

  describe '#serialize_to_params' do
    it 'returns a hash of params' do
      filter.instance_variable_set(:@match, :and)
      filter.model_class_name = 'TestModel'
      filter.instance_variable_set(:@order, 'desc')
      filter.instance_variable_set(:@order_type, 'created_at')
      filter.instance_variable_set(:@per_page, 10)
      filter.query_hash = [{ foo: 'bar' }]
      params = filter.serialize_to_params
      expect(params).to include(:wf_type, :wf_match, :wf_model, :wf_order, :wf_order_type, :wf_per_page, :data_hash)
    end
  end
end
