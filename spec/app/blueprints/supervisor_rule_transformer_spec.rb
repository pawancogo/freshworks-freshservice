# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SupervisorRuleTransformer do
  let(:module_handler) { described_class.new }

  context '#transform' do
    let(:object) { double('Object', filter_data: filter_data, action_data: action_data) }
    let(:filter_data) do
      [{ name: 'name', operator: 'is', value: 'chennai' }, { name: 'priority', operator: 'is', value: '1' }]
    end
    let(:action_data) { [{ name: 'name', value: 'chennai - processing' }, { name: 'priority', value: '2' }] }
    let(:result_hash) { {} }
    let(:dependency_hash) { {} }

    before do
      allow(module_handler).to receive(:transform_conditions).and_return(filter_data)
      allow(module_handler).to receive(:transform_actions).and_return(action_data)
      allow(module_handler).to receive(:dependency_hash).and_return(dependency_hash)
    end

    it 'transforms filter_data and action_data correctly' do
      transformed_result, transformed_dependency = module_handler.transform(result_hash, object)

      expect(transformed_result[:filter_data]).to eq(filter_data)
      expect(transformed_result[:action_data]).to eq(action_data)
      expect(transformed_dependency).to eq(dependency_hash)
    end

    it 'calls transform_conditions with filter_data' do
      module_handler.transform(result_hash, object)
      expect(module_handler).to have_received(:transform_conditions).with(filter_data)
    end

    it 'calls transform_actions with action_data' do
      module_handler.transform(result_hash, object)
      expect(module_handler).to have_received(:transform_actions).with(action_data)
    end
  end

  describe '#transform_conditions' do
    let(:condition_data) do
      [
        { name: 'name', operator: 'is', value: 'chennai' },
        { name: 'priority', operator: 'is', value: '1' }
      ]
    end

    before do
      allow(module_handler).to receive(:transform_nested_fields)
      allow(module_handler).to receive(:transform_custom_field_name)
      allow(module_handler).to receive(:transform_field_values)
    end

    context 'when condition_data is blank' do
      it 'returns the condition_data as is' do
        expect(module_handler.safe_send(:transform_conditions, [])).to eq([])
      end
    end

    context 'when condition_data is not blank' do
      it 'calls transform_nested_fields for each condition with nested_rules' do
        condition_data_with_nested = [
          { name: 'category', field_type: 'default_category', operator: 'is', value: 'Software',
            rule_type: 'nested_rule', nested_rules: [{ name: 'sub_category', value: 'MS Office' },
                                                     { name: 'item_category', value: ''}] }
        ]

        module_handler.safe_send(:transform_conditions, condition_data_with_nested)
        expect(module_handler).to have_received(:transform_nested_fields).with(condition_data_with_nested.first, :condition)
      end

      it 'calls transform_custom_field_name for each condition' do
        module_handler.safe_send(:transform_conditions, condition_data, false)
        condition_data.each do |condition|
          expect(module_handler).to have_received(:transform_custom_field_name).with(condition, :condition, false)
        end
      end

      it 'calls transform_field_values for each condition' do
        module_handler.safe_send(:transform_conditions, condition_data, false)
        condition_data.each do |condition|
          expect(module_handler).to have_received(:transform_field_values).with(condition, :condition)
        end
      end

      it 'not calls transform_nested_fields since nested rule is not present' do
        module_handler.safe_send(:transform_conditions, condition_data)
        condition_data.each do |condition|
          expect(module_handler).not_to have_received(:transform_nested_fields).with(condition, :condition)
        end
      end
    end

    context 'when condition name is hours_since_custom_status' do
      it 'transforms status_id using transform_status_value' do
        condition = { name: 'hours_since_custom_status', status_id: '1' }
        allow(module_handler).to receive(:transform_status_value).with('1').and_return('transformed_status_id')

        module_handler.send(:transform_conditions, [condition])

        expect(condition[:status_id]).to eq('transformed_status_id')
      end
    end

    context 'when condition name is not hours_since_custom_status' do
      it 'does not transform status_id' do
        condition = { name: 'non status field', status_id: '1' }
        allow(module_handler).to receive(:transform_status_value)

        module_handler.send(:transform_conditions, [condition])

        expect(module_handler).not_to have_received(:transform_status_value)
        expect(condition[:status_id]).to eq('1')
      end
    end
  end

  describe '#transform_actions' do
    let(:action_data) do
      [
        { name: 'name', value: 'chennai - processing' },
        { name: 'priority', value: '2' }
      ]
    end

    before do
      allow(module_handler).to receive(:transform_nested_fields)
      allow(module_handler).to receive(:transform_custom_field_name)
      allow(module_handler).to receive(:transform_field_values)
      allow(module_handler).to receive(:transform_special_action)
    end

    context 'when action_data is blank' do
      it 'returns the action_data as is' do
        expect(module_handler.safe_send(:transform_actions, [])).to eq([])
      end
    end

    context 'when action_data is not blank' do
      it 'calls transform_nested_fields for each action with nested_rules' do
        action_data_with_nested = [
          { name: 'name', nested_rules: [{ name: 'nested_name' }] }
        ]
        module_handler.safe_send(:transform_actions, action_data_with_nested)
        expect(module_handler).to have_received(:transform_nested_fields).with(action_data_with_nested.first, :action)
      end

      it 'calls transform_custom_field_name for each action' do
        module_handler.safe_send(:transform_actions, action_data, false)
        action_data.each do |action|
          expect(module_handler).to have_received(:transform_custom_field_name).with(action, :action, false)
        end
      end

      it 'calls transform_field_values for each action' do
        module_handler.safe_send(:transform_actions, action_data, false)
        action_data.each do |action|
          expect(module_handler).to have_received(:transform_field_values).with(action, :action)
        end
      end

      it 'calls transform_special_action for each action' do
        action_data = [{ name: 'add_task', field_type: 'custom_text' }]
        module_handler.safe_send(:transform_actions, action_data, false)
        action_data.each do |action|
          expect(module_handler).to have_received(:transform_special_action).with(action)
        end
      end

      it 'returns the transformed action_data' do
        module_handler.safe_send(:transform_actions, action_data, true)
        action_data.each do |action|
          expect(module_handler).not_to have_received(:transform_nested_fields).with(action, :action)
        end
      end
    end
  end

  describe '#transform_special_action' do
    before do
      allow(module_handler).to receive(:transform_add_task)
      allow(module_handler).to receive(:transform_send_email_to_group)
      allow(module_handler).to receive(:transform_send_email_to_agent)
      allow(module_handler).to receive(:transform_send_email_to_requester)
    end

    context 'when action has a supported custom field' do
      it 'does not call any transformation method' do
        action = { name: 'add_task1', field_type: 'custom_text' }
        module_handler.safe_send(:transform_special_action, action)
        expect(module_handler).not_to have_received(:transform_add_task)
      end
    end

    context 'when action does not have a field type' do
      it 'calls the appropriate transformation method' do
        action = { name: 'add_task' }
        module_handler.safe_send(:transform_special_action, action)
        expect(module_handler).to have_received(:transform_add_task).with(action)
      end

      it 'does not call transformation method if method does not exist' do
        action = { name: 'non_existent_action' }
        expect { module_handler.safe_send(:transform_special_action, action) }.not_to raise_error
      end

      it 'calls the appropriate send_email_to_group method' do
        action = { name: 'send_email_to_group' }
        module_handler.safe_send(:transform_special_action, action)
        expect(module_handler).to have_received(:transform_send_email_to_group).with(action)
      end

      it 'calls the appropriate send_email_to_agent method' do
        action = { name: 'send_email_to_agent' }
        module_handler.safe_send(:transform_special_action, action)
        expect(module_handler).to have_received(:transform_send_email_to_agent).with(action)
      end

      it 'calls the appropriate send_email_to_requester method' do
        action = { name: 'send_email_to_requester' }
        module_handler.safe_send(:transform_special_action, action)
        expect(module_handler).to have_received(:transform_send_email_to_requester).with(action)
      end
    end
  end

  describe '#transform_add_task' do
    before do
      allow(module_handler).to receive(:transform_value).with(:user_id, 'sample@gmail.com').and_return('transformed_user_1')
      allow(module_handler).to receive(:transform_value).with(:group_id, '1').and_return('transformed_group_1')
    end
    it 'transforms assign_to, workspace_id, group_belongs, and custom_field' do
      action = { assign_to: 'sample@gmail.com', workspace_id: '1', group_belongs: '1', custom_field: { name: 'cf_sample_field_1', value: 'prakash' } }
      allow(module_handler).to receive(:transform_workspace_value).with('1').and_return('transformed_workspace_1')
      allow(module_handler).to receive(:transform_task_custom_fields).with({ name: 'cf_sample_field_1', value: 'prakash' }).and_return({ name: 'transformed_custom_1', value: 'prakash' })

      module_handler.safe_send(:transform_add_task, action)

      expect(action[:assign_to]).to eq('transformed_user_1')
      expect(action[:workspace_id]).to eq('transformed_workspace_1')
      expect(action[:group_belongs]).to eq('transformed_group_1')
      expect(action[:custom_field]).to eq({ name: 'transformed_custom_1', value: 'prakash' })
    end

    it 'handles missing optional fields gracefully' do
      action = { assign_to: 'sample@gmail.com', group_belongs: '1' }
      module_handler.safe_send(:transform_add_task, action)

      expect(action[:assign_to]).to eq('transformed_user_1')
      expect(action[:group_belongs]).to eq('transformed_group_1')
      expect(action.key?(:workspace_id)).to eq(false)
      expect(action.key?(:custom_field)).to eq(false)
    end
  end

  describe '#transform_send_email_to_group' do
    before do
      allow(module_handler).to receive(:transform_value).with(:group_id, '1').and_return('transformed_group_1')
    end

    it 'transforms email_from and email_to' do
      action = { email_from: '10', email_to: '1' }
      allow(module_handler).to receive(:transform_value).with(:user_id, '10').and_return('transformed_user_1')
      module_handler.safe_send(:transform_send_email_to_group, action)

      expect(action[:email_from]).to eq('transformed_user_1')
      expect(action[:email_to]).to eq('transformed_group_1')
    end

    it 'handles missing email_from gracefully' do
      action = { email_to: '1' }
      module_handler.safe_send(:transform_send_email_to_group, action)

      expect(action.key?(:email_from)).to eq(false)
      expect(action[:email_to]).to eq('transformed_group_1')
    end
  end

  describe '#transform_send_email_to_agent' do
    before do
      allow(module_handler).to receive(:transform_value).with(:user_id, '1').and_return('transformed_user_1')
      allow(module_handler).to receive(:transform_value).with(:user_id, '10').and_return('transformed_user_2')
    end

    def test_transform_email_from_and_to(method_name)
      action = { email_from: '1', email_to: '10' }
      module_handler.safe_send(method_name, action)

      expect(action[:email_from]).to eq('transformed_user_1')
      expect(action[:email_to]).to eq('transformed_user_2')
    end

    it 'transforms email_from and email_to' do
      test_transform_email_from_and_to(:transform_send_email_to_agent)
      test_transform_email_from_and_to(:transform_send_email_to_requester)
    end

    def test_handle_missing_email_from(method_name)
      action = { email_to: '10' }
      module_handler.safe_send(method_name, action)

      expect(action.key?(:email_from)).to eq(false)
      expect(action[:email_to]).to eq('transformed_user_2')
    end

    it 'handles missing email_from gracefully' do
      test_handle_missing_email_from(:transform_send_email_to_agent)
      test_handle_missing_email_from(:transform_send_email_to_requester)
    end

    def test_handle_missing_email_to(method_name)
      action = { email_from: '1' }
      module_handler.safe_send(method_name, action)

      expect(action[:email_from]).to eq('transformed_user_1')
      expect(action.key?(:email_to)).to eq(false)
    end

    it 'handles missing email_to gracefully' do
      test_handle_missing_email_to(:transform_send_email_to_agent)
      test_handle_missing_email_to(:transform_send_email_to_requester)
    end
  end

  describe '#transform_field_values' do
    it 'transforms value when present' do
      data = { name: 'fname', value: 'freshworks 1billion' }
      allow(module_handler).to receive(:transform_value).with('fname', 'freshworks 1billion', :name).and_return('freshworks_1billion')
      module_handler.safe_send(:transform_field_values, data, :condition)

      expect(data[:value]).to eq('freshworks_1billion')
    end

    it 'does nothing when value is blank' do
      data = { name: 'field_name', value: '' }
      module_handler.safe_send(:transform_field_values, data, :condition)

      expect(data[:value]).to eq('')
    end
  end

  describe '#transform_source_value' do
    it 'constructs dependency for valid source value' do
      source = double('Source', choice_id: '1')
      allow(Account.current).to receive(:ticket_sources_from_cache).and_return([source])
      allow(module_handler).to receive(:construct_dependency).with(source).and_return('transformed_source_name')

      expect(module_handler.safe_send(:transform_source_value, '1')).to eq('transformed_source_name')
      expect(module_handler).to have_received(:construct_dependency).with(source)
    end

    it 'does nothing for invalid source value' do
      allow(Account.current).to receive(:ticket_sources_from_cache).and_return([])
      allow(module_handler).to receive(:construct_dependency).with(nil).and_return('')

      expect(module_handler.safe_send(:transform_source_value, 'invalid')).to eq('')
      expect(module_handler).to have_received(:construct_dependency).with(nil)
    end
  end

  describe '#transform_status_value' do
    it 'constructs dependency for valid status value' do
      status = double('Status', status_id: '1')
      allow(Account.current).to receive(:ticket_statuses).and_return([status])
      allow(module_handler).to receive(:construct_dependency).with(status).and_return('transformed_status_value')

      expect(module_handler.safe_send(:transform_status_value, '1')).to eq('transformed_status_value')
      expect(module_handler).to have_received(:construct_dependency).with(status)
    end

    it 'does nothing for invalid status value' do
      allow(Account.current).to receive(:ticket_statuses).and_return([])
      allow(module_handler).to receive(:construct_dependency).with(nil).and_return('')

      expect(module_handler.safe_send(:transform_source_value, 'invalid')).to eq('')
      expect(module_handler).to have_received(:construct_dependency).with(nil)
    end
  end

  describe '#transform_custom_field_name' do
    it 'transforms name of custom field' do
      data = { name: 'gf_lf_bigint_01', field_type: 'custom_text' }
      allow(module_handler).to receive(:transform_field_to_api_name).with('gf_lf_bigint_01', 'custom_text', :condition).and_return('transformed_field_name')
      module_handler.safe_send(:transform_custom_field_name, data, :condition, true)

      expect(data[:name]).to eq('transformed_field_name')
      expect(data[:field_type]).to eq('custom_text') # retains field_type as it is
    end

    it 'transforms name of default field' do
      data = { name: 'gf_lf_bigint_01', field_type: 'custom_text' }
      allow(module_handler).to receive(:transform_field_to_api_name).with('gf_lf_bigint_01', 'custom_text', :condition).and_return('transformed_field_name')
      module_handler.safe_send(:transform_custom_field_name, data, :condition, false)

      expect(data[:name]).to eq('gf_lf_bigint_01')
      expect(data[:field_type]).to eq('custom_text') # retains field_type as it is
    end

    it 'does nothing when name is blank' do
      data = { name: '', field_type: 'custom_text' }
      module_handler.safe_send(:transform_custom_field_name, data, :condition, false)

      expect(data[:name]).to eq('')
      expect(data[:field_type]).to eq('custom_text') # retains field_type as it is
    end
  end

  describe '#transform_nested_fields' do
    it 'should call transform conditions' do
      data = { name: 'category', field_type: 'default_category', operator: 'is', value: 'Software', rule_type: 'nested_rule',
               nested_rules: [{ name: 'sub_category', value: 'MS Office' }, { name: 'item_category', value: '' }] }

      transformed_nested_data = [{ name: 'sub_category_transformed', value: 'ms_office_transformed' }, { name: 'item_category_transformed', value: '' }]
      allow(module_handler).to receive(:transform_conditions).with(data[:nested_rules], true).and_return(transformed_nested_data)

      expect(module_handler.safe_send(:transform_nested_fields, data, :condition)).to eq(transformed_nested_data)
      expect(module_handler).to have_received(:transform_conditions).with(data[:nested_rules], true)
    end

    it 'should call transform actions' do
      data = { name: 'category', field_type: 'default_category', operator: 'is', value: 'Software', rule_type: 'nested_rule',
               nested_rules: [{ name: 'sub_category', value: 'MS Office' }, { name: 'item_category', value: '' }] }

      transformed_nested_data = [{ name: 'sub_category_transformed', value: 'ms_office_transformed' }, { name: 'item_category_transformed', value: '' }]
      allow(module_handler).to receive(:transform_actions).with(data[:nested_rules], true).and_return(transformed_nested_data)
      expect(module_handler.safe_send(:transform_nested_fields, data, :action)).to eq(transformed_nested_data)

      expect(module_handler).to have_received(:transform_actions).with(data[:nested_rules], true)
    end

    it 'does nothing when data kind is invalid' do
      data = { name: 'category', field_type: 'default_category', operator: 'is', value: 'Software' }
      allow(module_handler).to receive(:transform_conditions).with(data[:nested_rules]).and_return(nil)
      allow(module_handler).to receive(:transform_actions).with(data[:nested_rules]).and_return(nil)

      expect(module_handler.safe_send(:transform_nested_fields, data, :rule_action)).to eq(nil)
      expect(module_handler).to_not have_received(:transform_conditions).with(data[:nested_rules])
      expect(module_handler).to_not have_received(:transform_actions).with(data[:nested_rules])
      expect(data).to eq(data)  # validaitng whether data remains unchanged
    end

    it 'should update api name for category_name' do
      data = { name: 'category', field_type: 'default_category', category_name: 'category', value: 'Software',
               nested_rules: [{ name: 'sub_category', value: 'MS Office' }] }

      transformed_nested_data = [{ name: 'sub_category_transformed', value: 'ms_office_transformed' }]
      allow(module_handler).to receive(:transform_actions).with(data[:nested_rules], true).and_return(transformed_nested_data)
      allow(module_handler).to receive(:transform_field_to_api_name).with(data[:category_name], data[:field_type], :action).and_return('category_name_transformed')
      allow(module_handler).to receive(:transform_conditions).with(data[:nested_rules], true).and_return(nil)

      expect(module_handler.safe_send(:transform_nested_fields, data, :action)).to eq(transformed_nested_data)
      expect(module_handler).to_not have_received(:transform_conditions).with(data[:nested_rules], true)
      expect(module_handler).to have_received(:transform_actions).with(data[:nested_rules], true)
      expect(data[:category_name]).to eq('category_name_transformed')
    end
  end

  describe '#transform_add_watcher' do
    before do
      allow(module_handler).to receive(:transform_value).with(:agent_id, '1').and_return('transformed_agent_1')
      allow(module_handler).to receive(:transform_value).with(:agent_id, nil).and_return(nil)
      allow(module_handler).to receive(:transform_value).with(:agent_id, '').and_return('')
    end

    it 'transforms value when present' do
      action = { value: '1' }
      module_handler.safe_send(:transform_add_watcher, action)
      expect(action[:value]).to eq('transformed_agent_1')
    end

    it 'handles nil value gracefully' do
      action = { value: nil }
      module_handler.safe_send(:transform_add_watcher, action)
      expect(action[:value]).to eq(nil)
    end

    it 'handles empty string value gracefully' do
      action = { value: '' }
      module_handler.safe_send(:transform_add_watcher, action)
      expect(action[:value]).to eq('')
    end

    it 'does nothing when value is not present' do
      action = {}
      module_handler.safe_send(:transform_add_watcher, action)
      expect(action[:value]).to eq(nil)
    end
  end

  it 'should transform Add Note action with inline images' do
    src_url = "https://attachment.#{AppConfig[:base_domain][Rails.env]}/inline/attachment?token=eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJpZCI6MiwiZG9tYWluIjoibG9jYWxob3N0LmZyZXNoc2VydmljZS1kZXYuY29tIiwidHlwZSI6MX0.oOpUDxx8v_eS3ICgUvPl4_nTR81qKW4tnjg6-e1CgHs"
    att = Account.current.attachments.new
    att_attrs = {
      attachable_type: 'Tickets Image Upload',
      content_content_type: 'image/png',
      content_file_name: "#{Faker::Lorem.characters(number: 10)}.png",
      content_file_size: Faker::Number.number(digits: 5),
      description: 'private',
      id: Faker::Number.number(digits: 5),
    }
    att.attributes = att_attrs
    action = {
      name: 'add_comment',
      comment: "<p><b><span style=\"background-color: rgb(255, 255, 0);\">#{Faker::Lorem.characters(number: 50)}</span></b></p><p><b><span style=\"background-color: rgb(255, 255, 0);\"><br></span></b></p><p><b><span style=\"background-color: rgb(255, 255, 0);\"></span></b></p><p><b>"\
        "<img style=\"cursor: default;\" data-store-type=\"1\" data-id=\"2\" class=\"inline-image\" src=\"#{src_url}\"></b></p><b><br></b><p></p>\r\n"
    }
    allow_any_instance_of(Account.current.attachments.class).to receive(:find_by).and_return(att)

    module_handler.safe_send(:transform_add_comment, action)

    expect(action.dig(:inline_images, src_url, :id)).to eq(att_attrs[:id])
  end
end
