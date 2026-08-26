# frozen_string_literal: true

require 'spec_helper'

RSpec.describe EmailConfigBlueprint do
  include EmailConfigsHelper

  before_all do
    @email_config = create_email_config(workspace_id: 2)
    @account.reload
    @account.technicians.first.make_current
  end

  describe 'JSON render' do

    it 'should render skeleton fields' do
      expected_keys = %w(id created_at updated_at name to_email reply_email active primary_role group_id department_id)
      json = EmailConfigBlueprint.render_as_json(@email_config, view: :skeleton)
      (json.keys).should be_eql(expected_keys)
      skeleton_value_check(json)
    end

    it 'should have workspace_id field if esm enhancements enabled' do
      expected_keys = %w(id created_at updated_at name to_email reply_email active primary_role group_id department_id category is_custom_mailbox workspace_id)
      json = EmailConfigBlueprint.render_as_json(@email_config, view: :central_skeleton)
      (json.keys).should be_eql(expected_keys)
      expect(json['workspace_id']).to eq(@email_config.workspace_id)
    end

    it 'should render central_heavy_fields fields' do
      json = EmailConfigBlueprint.render_as_json(@email_config, view: :central_heavy_fields)
      expect(json['is_custom_mailbox']).to eq(!!@email_config.custom_mailbox)
    end

    it 'should render private_api_index fields' do
      expected_keys = %w(id created_at updated_at name to_email reply_email active primary_role group_id department_id workspace_id)
      json = EmailConfigBlueprint.render_as_json(@email_config, view: :private_api_index)
      expect(json.keys).to match_array(expected_keys)
    end

    it 'should render channel_api_index fields' do
      expected_keys = %w(id created_at updated_at name to_email reply_email active primary_role group_id department_id workspace_id custom_mailbox)
      json = EmailConfigBlueprint.render_as_json(@email_config, view: :channel_api_index)
      expect(json.keys).to match_array(expected_keys)
    end

    it 'should render compact fields' do
      expected_keys = %w(id reply_email primary_role custom_mailbox)
      json = EmailConfigBlueprint.render_as_json(@email_config, view: :compact)
      expect(json.keys).to match_array(expected_keys)
    end

    def skeleton_value_check(json)
      check_attr_ids(json)
      compare_email_values(json)
      expect(json['name']).to eq(@email_config.name)
      expect(json['active']).to eq(@email_config.active)
      expect(json['primary_role']).to eq(@email_config.primary_role)
    end

    def check_attr_ids(json)
      expect(json['id']).to eq(@email_config.id)
      expect(json['group_id']).to eq(@email_config.group_id)
      expect(json['department_id']).to eq(@email_config.department_id)
    end

    def compare_email_values(json)
      expect(json['to_email']).to eq(@email_config.to_email)
      expect(json['reply_email']).to eq(@email_config.reply_email)
    end

    def central_skeleton_value_check(json)
      expect(json['category']).to eq(@email_config.category)
      expect(json['is_custom_mailbox']).to eq(!!@email_config.custom_mailbox)
    end
  end
end
