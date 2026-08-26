# frozen_string_literal: false
require 'spec_helper'

describe Itil::WorkflowActionCentralMethods do
  setup :activate_authlogic
  include TicketHelper
  include Itil::WorkflowActionCentralMethods
  include Itil::WorkflowNodeCentralMethods
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::BoLegoHelper
  include WorkspaceHelper

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  before_all do
    @lf_user_field = create_ticket_lookup_field
    @msf_user_field = create_multi_lookup_field
    @lf_agent_field = create_ticket_lookup_field({data_source: 2})
    @change_lookup_field = create_change_lookup_field
    @change_msf_field = create_change_multi_lookup_field
    @user = add_test_agent
    Account.current.clear_er_wf_approval_group_ui_migration!
  end

  def account
    Account.current
  end

  context 'Action' do
    it 'build action changes for ticket multi lookup - update_to_ms' do
      user1 = add_test_agent
      user2 = add_test_agent
      @module_type = 'ticket'
      node_changes = [nil, {target: 'ticket', actions: [{name: @msf_user_field.prefered_ff_col, value: [user1.id, user2.id], field_type: 'custom_multi_lookup', setter: 'update_to_ms', multilevel_key: 'Ticket fields'}]}]
      result = build_action_changes(node_changes)
      expect(result).not_to be_nil
    end

    it 'build action changes for ticket lookup - update_to_lf' do
      user1 = add_test_agent
      @module_type = :ticket
      node_changes = [nil, {target: 'ticket', actions: [{name: @lf_user_field.prefered_ff_col, value: user1.id, field_type: 'custom_lookup', setter: 'update_to_lf', multilevel_key: 'Ticket fields'}]}]
      allow(self).to receive(:workspace).and_return(Account.current)
      result = build_action_changes(node_changes)
      expect(result).not_to be_nil
    end

    it 'build action changes for ticket custom object lookup - update_to_lf' do
      @module_type = :ticket
      test_bo, dummy_entity = create_test_bo
      allow(Lego::LegoEntity).to receive(:find).and_return(dummy_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      custom_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      node_changes = [nil, {target: 'ticket', actions: [{name: custom_lookup_field.prefered_ff_col, value: 1, field_type: 'custom_lookup', setter: 'update_to_lf', multilevel_key: 'Ticket fields'}]}]
      allow(self).to receive(:workspace).and_return(Account.current)
      result = build_action_changes(node_changes)
      expect(result).not_to be_nil
    ensure
      custom_lookup_field.destroy
      test_bo.destroy
    end

    it 'build action changes for ticket lookup - send email to' do
      action_name = 'send_email_to'
      @module_type = :ticket
      node_changes = [nil, {target: 'ticket', actions: [{name: action_name, email_to: {user: [], rg_list: [], sr_lookup_fields: {}, lookup_data: [@lf_user_field.name]}, email_subject: '', email_body: Faker::Lorem.sentence}]}]
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:email_to][1].compact[0]
      expect(expected_field.to_s).to eq(@lf_user_field.label.to_s)
    end

    it 'build action changes - add_a_cc' do
      action_name = 'add_a_cc'
      @module_type = :ticket
      node_changes = [nil, {target: 'ticket', actions: [{name: action_name, value: 'test1@gmail.com'}]}]
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][1]
      expect(expected_field.to_s).to eq("test1@gmail.com")
    end

    it 'build action changes - add_a_cc when flag is enabled' do
      action_name = 'add_a_cc'
      @module_type = :ticket
      allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
      node_changes = [nil, {target: 'ticket', actions: [{name: action_name, value:[@lf_user_field.name], external_emails: 'test1@gmail.com'}]}]
      result = build_action_changes(node_changes)
      new_cc_emails = result["1_#{action_name}"][:name][1].flatten.compact.map(&:to_s)
      expect(new_cc_emails).to include("test1@gmail.com")
    end

    it 'build action changes for ticket lookup - send approval mail to' do
      action_name = 'send_approval_mail'
      @module_type = 'ticket'
      node_changes = [nil, {target: 'ticket', actions: [{name: action_name, lookup_data: [@msf_user_field.name], value: []}]}]
      @module_type = 'ticket'
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:id][1][0]
      expect(expected_field).to be(@msf_user_field.name)
    end

    it 'get ticket lookup changes' do
      action = {name: 'send_approval_mail', lookup_data: [@lf_user_field.name], value: [@lf_user_field.name]}
      @module_type = 'ticket'
      result = fetch_lookup_values(action)
      expect(result).not_to be_nil
    end

    it 'build action changes for ticket lookup - Add Watcher' do
      action_name = 'add_watcher'
      node_changes = [nil, {target: 'ticket', actions: [{name: action_name, lookup_data: [@lf_agent_field.name]}]}]
      @module_type = 'ticket'
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:id][1][0]
      expect(expected_field).to be(@lf_agent_field.name)
    end

    it 'build action changes for problem - Add Watcher' do
      action_name = 'add_itil_watcher'
      user = add_test_agent
      node_changes = [nil, {target: 'problem', actions: [{name: action_name, value: [user.id]}]}]
      @module_type = :problem
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:name][1][0]
      expect(expected_field).to be_eql(user.name)
    end

    it 'build action changes for ticket lookup - Assign to agent' do
      action_name = 'responder_id'
      node_changes = [nil, {target: 'ticket', actions: [{name: action_name, lookup_data: [@lf_agent_field.name]}]}]
      @module_type = 'ticket'
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:id][1][0]
      expect(expected_field).to be(@lf_agent_field.name)
    end

    it 'build action changes for change - send approval mail to with only lookup fields' do
      action_name = 'send_approval_mail'
      @module_type = :change
      node_changes = [nil, {target: 'change', actions: [{name: action_name, lookup_data: [@change_msf_field.name], value: []}]}]
      @module_type = :change
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:mail_list][1][:user_list][0]
      expect(expected_field).to eq(@change_msf_field.label)
    end

    it 'build action changes for change - send approval mail to with lookup and agent' do
      action_name = 'send_approval_mail'
      @module_type = :change
      node_changes = [nil, {target: 'change', actions: [{name: action_name, lookup_data: [@change_msf_field.name], value: [user_data: @user.id], approval_type: '1'}]}]
      @module_type = :change
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:mail_list][1][:user_list][0]
      expect(expected_field).to eq(@change_msf_field.label)
      expected_field = result["1_#{action_name}"][:mail_list][1][:user_ids][0][:user_data]
      expect(expected_field).to eq(@user.id)
    end

    it 'build action changes for change - send approval mail to with lookup and cab' do
      action_name = 'send_approval_mail'
      @module_type = :change
      cab = create_itil_cab
      node_changes = [nil, {target: 'change', actions: [{name: action_name, lookup_data: [@change_msf_field.name], value: [cab_agents: @user.id, cab_data: cab.id], approval_type: '1'}]}]
      @module_type = :change
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:mail_list][1][:user_list][0]
      expect(expected_field).to eq(@change_msf_field.label)
      expected_cab_agent = result["1_#{action_name}"][:mail_list][1][:user_ids][0][:cab_agents]
      expect(expected_cab_agent).to eq(@user.id)
      expected_cab = result["1_#{action_name}"][:mail_list][1][:user_ids][0][:cab_data]
      expect(expected_cab).to eq(cab.id)
    end

    it 'build action changes for change multi lookup - update_to_ms' do
      user1 = add_test_agent
      user2 = add_test_agent
      @module_type = :change
      node_changes = [nil, {target: 'change', actions: [{name: @change_msf_field.column_name, value: [user1.id, user2.id], field_type: 'custom_multi_lookup', setter: 'update_to_ms', multilevel_key: 'Change fields'}]}]
      allow(self).to receive(:workspace).and_return(Account.current)
      result = build_action_changes(node_changes)
      expect(result['1_custom_multi_lookup'][:field_name]).to eq(@change_msf_field.label)
    end

    it 'build action changes for change lookup - update_to_lf' do
      user1 = add_test_agent
      @module_type = :change
      node_changes = [nil, {target: 'change', actions: [{name: @change_lookup_field.column_name, value: user1.id, field_type: 'custom_lookup', setter: 'update_to_lf', multilevel_key: 'Change fields'}]}]
      allow(self).to receive(:workspace).and_return(Account.current)
      result = build_action_changes(node_changes)
      expect(result['1_custom_lookup'][:field_name]).to eq(@change_lookup_field.label)
    end

    it 'build action changes for change lookup - send email to' do
      action_name = 'send_email_to'
      @module_type = :change
      node_changes = [nil, {target: 'change', actions: [{name: action_name, email_to: {user: [], rg_list: [], cab:[], sr_lookup_fields: {}, lookup_data: [@change_lookup_field.name]}, email_subject: '', email_body: Faker::Lorem.sentence}]}]
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:email_to][1].compact[0]
      expect(expected_field.to_s).to eq(@change_lookup_field.label.to_s)
    end

  end

  context 'Approval Migration - Ticket' do
    it 'Data tranformation via UI with dummy update' do
      @module_type = :ticket
      Account.current.clear_ticket_fields_from_cache
      node_changes = [{ target: 'ticket', actions: Array.wrap(ticket_old_format_all) }, { target: 'ticket', actions: Array.wrap(ticket_new_format_all) }]
      allow(self).to receive(:workspace).and_return(Account.current)
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      result = build_action_changes(node_changes)
      expect(result.keys).to be_eql([:target_type])
    end

    it 'Data tranformation via UI with valid updates' do
      @module_type = :ticket
      Account.current.clear_ticket_fields_from_cache
      old_format_data = ticket_old_format_all
      old_format_data[:value].delete('-3')
      node_changes = [{ target: 'ticket', actions: Array.wrap(old_format_data) }, { target: 'ticket', actions: Array.wrap(ticket_new_format_all) }]
      allow(self).to receive(:workspace).and_return(Account.current)
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      result = build_action_changes(node_changes)
      expect(result['1_send_approval_mail'][:mail_list].last - result['1_send_approval_mail'][:mail_list].first).to be_eql(['Reporting Manager'])
    end

    def ticket_old_format_all
      { name: 'send_approval_mail', lookup_data: [@lf_user_field.name],
        value: ['0', '-3', 'cf_custom_sr_lookup_970000108', @agent.id.to_s], sr_lookup_fields: { "274": [{ name: 'Adobe Illustrator CC.custom sr lookup', value: 'cf_custom_sr_lookup_970000108' }] }, email_from: '15', approval_type: '1' }
    end

    def ticket_new_format_all
      field_name = @lf_user_field.name
      { name: 'send_approval_mail', group_name: 'group 1', default_template: 0,
        value: [{ type: 'lookup_data', value: field_name }, { type: 'sr_lookup_fields', value: '274.cf_custom_sr_lookup_970000108' }, { type: 'const_users', value: 0 }, { type: 'const_users', value: -3 }, { type: 'user_data', value: @agent.id.to_s }], meta: { lookup_data: { "#{field_name}": { name: 'Ticket Fields.Ticket lookup', value: field_name } }, sr_lookup_fields: { "274": { cf_custom_sr_lookup_970000108: { name: 'Adobe Illustrator CC.custom sr lookup', value: 'cf_custom_sr_lookup_970000108' } } } }, approval_type: 1, email_from: 15 }
    end
  end

  context 'Approval Migration - Change' do
    it 'Data tranformation via UI with dummy update' do
      @module_type = :change
      Account.current.clear_change_fields_from_cache
      node_changes = [change_old_format_all, change_new_format_all]
      allow(self).to receive(:workspace).and_return(Account.current)
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      result = build_action_changes(node_changes)
      expect(result.keys).to be_eql([:target_type])
    end

    it 'Data tranformation via UI with valid updates' do
      @module_type = :change
      Account.current.clear_change_fields_from_cache
      old_format_data = change_old_format_all
      old_format_data[:actions].first.dig(:value, :user_data).delete('-3')
      node_changes = [old_format_data, change_new_format_all]
      allow(self).to receive(:workspace).and_return(Account.current)
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      result = build_action_changes(node_changes)
      expect(result['1_send_approval_mail'][:mail_list].last[:user_ids] - result['1_send_approval_mail'][:mail_list].first[:user_ids]).to be_eql(['-3'])
    end

    it 'valid update new format source and target' do
      @module_type = :change
      Account.current.clear_change_fields_from_cache
      old_format_data = change_new_format_all
      old_format_data[:actions].first.dig(:value).delete({ type: 'const_users', value: '-10' })
      node_changes = [old_format_data, change_new_format_all]
      allow(self).to receive(:workspace).and_return(Account.current)
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      result = build_action_changes(node_changes)
      expect(result['1_send_approval_mail'][:mail_list].last[:user_ids] - result['1_send_approval_mail'][:mail_list].first[:user_ids]).to be_eql(['-10'])
    end

    it 'handle nil cases' do
      @module_type = :change
      obj = Object.new.extend(Itil::WorkflowActionCentralMethods)
      res = obj.send(:get_change_send_approval_changes, {}, {}, :send_approval_mail)
      expect(res).to be_nil
    end

    it 'valid update new formats with empty approval_types' do
      @module_type = :change
      Account.current.clear_change_fields_from_cache
      old_data = change_new_format_all
      new_data = change_new_format_all
      old_data[:actions].first.delete(:approval_type)
      new_data[:actions].first.delete(:approval_type)
      node_changes = [old_data, new_data]
      allow(self).to receive(:workspace).and_return(Account.current)
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      result = build_action_changes(node_changes)
      expect(result.keys).to be_eql([:target_type])
    end

    it 'shoule validate sanitize_appr_user_ids' do
      @module_type = :change
      new_data = change_new_format_all
      new_data[:actions].first[:value] << { type: 'readers', value: 'R1.agent' }
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      # validated new_data in new format
      old_user_ids, new_user_ids = sanitize_appr_user_ids([1, 2, 3], new_data[:actions].first[:value], {},
                                                          new_data[:actions].first)
      expect(old_user_ids).to be_eql([1, 2, 3])
      expect(new_user_ids.sort.uniq).to be_eql(['-10', '-3', '0', '1', @change_lookup_field.name])

      # validated old_data in new format
      old_data = change_new_format_all
      old_data[:actions].first[:value] << { type: 'readers', value: 'R1.agent' }
      old_user_ids, new_user_ids = sanitize_appr_user_ids(old_data[:actions].first[:value], [1, 2, 3],
                                                          old_data[:actions].first, {})
      expect(new_user_ids).to be_eql([1, 2, 3])
      expect(old_user_ids.sort.uniq).to be_eql(['-10', '-3', '0', '1', @change_lookup_field.name])
    end

    def change_old_format_all
      { target: 'change',
        actions: [{ name: 'send_approval_mail', lookup_data: ['lf_change_lookup_970000108'],
                    value: { user_data: ['-10', '0', '-3', @agent.id.to_s], cab_agents: @agent.id.to_s, cab_data: '124' }, approval_type: '1' }] }
    end

    def change_new_format_all
      field_name = @change_lookup_field
      { target: 'change',
        actions: [{ name: 'send_approval_mail', group_name: 'group 1', default_template: 0,
                    value: [{ type: 'lookup_data', value: field_name.name }, { type: 'const_users', value: '-10' }, { type: 'const_users', value: '0' }, { type: 'const_users', value: '-3' }, { type: 'user_data', value: @agent.id.to_s }, { type: 'cab_agents', value: @agent.id.to_s }], meta: { lookup_data: { field_name.name.to_s => { name: 'Change Fields.Change lookup', value: field_name.name } }, cab_data: ['124'] }, approval_type: '1' }] }
    end
  end

  it '#get_users_list should return system user user details for set_requester action' do
    su = @account.system_user_from_cache
    su_id = su.try(:id).to_s
    test_instance = Object.new.extend(::Itil::WorkflowActionCentralMethods)
    allow(test_instance).to receive(:account).and_return(@account)
    res = test_instance.safe_send(:get_users_list, [su_id], :set_requester)
    su_id.present? && begin
      expect(res).to be_present
    end
  end

  context 'To be approved by cases' do
    it 'build action changes for only agents' do
      user2 = add_test_agent
      action_name = 'send_approval_mail'
      @module_type = :change
      node_changes = [{target: 'change', actions: [{name: action_name, value: {user_data: [@user.id, user2.id]}, approval_type: '1'}]}, {target: 'change', actions: [{name: action_name, value: {user_data: [@user.id, user2.id]}, approval_type: '3'}]}]
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:approval_type][1]
      expect(expected_field).to eq('3')
    end

    it 'build action changes for only cab' do
      cab = create_itil_cab
      user2 = add_test_agent
      action_name = 'send_approval_mail'
      @module_type = :change
      node_changes = [{target: 'change', actions: [{name: action_name, value: {cab_agents: [@user.id, user2.id], cab_data: cab.id}, approval_type: '1'}]}, {target: 'change', actions: [{name: action_name, value: {cab_agents: [@user.id, user2.id], cab_data: cab.id}, approval_type: '3'}]}]
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:approval_type][1]
      expect(expected_field).to eq('3')
    end

    it 'build action changes with cab and agent' do
      cab = create_itil_cab
      user2 = add_test_agent
      action_name = 'send_approval_mail'
      @module_type = :change
      node_changes = [{target: 'change', actions: [{name: action_name, value: {cab_agents: @user.id, cab_data: cab.id, user_data: user2.id}, approval_type: '1'}]}, {target: 'change', actions: [{name: action_name, value: {cab_agents: @user.id, cab_data: cab.id, user_data: user2.id}, approval_type: '3'}]}]
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:approval_type][1]
      expect(expected_field).to eq('3')
    end

    it 'build action changes with change lookup' do
      action_name = 'send_approval_mail'
      @module_type = :change
      node_changes = [{target: 'change', actions: [{name: action_name, lookup_data: [@change_msf_field.name], value: {user_data: @user.id}, approval_type: '1'}]}, {target: 'change', actions: [{name: action_name, lookup_data: [@change_msf_field.name], value: {user_data: @user.id}, approval_type: '3'}]}]
      result = build_action_changes(node_changes)
      expected_field = result["1_#{action_name}"][:approval_type][1]
      expect(expected_field).to eq('3')
    end

    it 'build action changes for date related fields' do
      action_name = 'due_by'
      @module_type = 'ticket'
      date = '17 Mar, 2022'
      node_changes = [nil, {target: @module_type, actions: [{name: action_name, value: date}]}]

      result = build_action_changes(node_changes)

      expect(result["1_#{action_name}"][1]).to eq(date)
    end

    it 'build action changes for date related fields' do
      allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:custom_field_type_and_label_for_module).and_return(%w(custom_date Date))
      action_name = 'cf_date_1'
      @module_type = 'ticket'
      date = '17 Mar, 2022'
      node_changes = [nil, {target: @module_type, actions: [{name: action_name, value: date}]}]

      result = build_action_changes(node_changes)

      expect(result['1_custom_date'][:value][1]).to eq(date)
    end

    it 'should build action changes for asset end_of_life field' do
      action_name = 'end_of_life'
      @module_type = :configitem
      node_changes = [nil, {target: :asset, actions:[{name: 'end_of_life', date_field: 'true', date_only: 'true', value: 'Jul 31, 2022'}]}]
      actual_result = build_action_changes(node_changes)
      expected_result = {target_type: :asset, "1_#{action_name}" => [nil, 'Jul 31, 2022']}
      expect(expected_result).to eq(actual_result)
    end
  end

  it 'should fetch global field value' do
    allow_any_instance_of(Helpdesk::TicketField).to receive(:global_field_preferred_col?).and_return(true)
    allow(self).to receive(:workspace).and_return(Account.current)
    global_date = create_global_date_field
    @module_type = :ticket
    result = custom_field_type_and_label_for_module(global_date.prefered_ff_col)
    expect(result).not_to be_nil
    allow_any_instance_of(Helpdesk::TicketField).to receive(:global_field_preferred_col?).and_return(false)
    date_field = create_date_field
    result = custom_field_type_and_label_for_module(date_field.name)
    expect(result).not_to be_nil
  end

  context 'Capture request for approval changes' do
    it 'ticket - Request for approval added for first time' do
      @module_type = :ticket
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      node_changes = [nil, {target: 'ticket', actions: [{name: 'send_approval_mail', value: [{type: 'const_users', value: 0}], approval_type: 2, group_name: 'IT Group', meta: {}, default_template: 0}], proceed_when: 1}]
      result = build_action_changes(node_changes)
      actual_result = {approval_group_name: [nil, 'IT Group'], approval_group_template: [nil, 0], approval_type: [nil, '2'], mail_list: [[], ['Department Head']]}
      expect(result['1_send_approval_mail']).to eq(actual_result)
    end

    it 'ticket - updated GroupName, Approval Type and Proceed when' do
      @module_type = :ticket
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      node_changes = [{target: 'ticket', actions: [{name: 'send_approval_mail', value: [{type: 'const_users', value: 0}], approval_type: 2, group_name: 'IT Group', meta: {}}], proceed_when: 1}, {target: 'ticket', actions: [{name: 'send_approval_mail', value: [{type: 'const_users', value: 0}], approval_type: 3, group_name: 'IT Group One', meta: {}}], proceed_when: 3}]
      result = build_action_changes(node_changes)
      actual_result = { approval_group_name: ['IT Group', 'IT Group One'], approval_type:  %w[2 3]}
      expect(result['1_send_approval_mail']).to eq(actual_result)
    end

    it 'ticket - updated Members alone' do
      @module_type = :ticket
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      node_changes = [{target: 'ticket', actions: [{name: 'send_approval_mail', value: [{type: 'const_users', value: 0}], approval_type: 2, group_name: 'IT Group', meta: {}}], proceed_when: 1}, {target: 'ticket', actions: [{name: 'send_approval_mail', value: [{type: 'const_users', value: 0}, {type: 'const_users', value: -3}], approval_type: 2, group_name: 'IT Group', meta: {}}], proceed_when: 1}]
      result = build_action_changes(node_changes)
      actual_result = {mail_list: [['Department Head'], ['Department Head', 'Reporting Manager']]}
      expect(result['1_send_approval_mail']).to eq(actual_result)
    end

    it 'ticket - updated template type alone' do
      @module_type = :ticket
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      node_changes = [{target: 'ticket', actions: [{name: 'send_approval_mail', value: [{type: 'const_users', value: 0}], approval_type: 2, group_name: 'IT Group', meta: {}, default_template: 0}], proceed_when: 1}, {target: 'ticket', actions: [{name: 'send_approval_mail', value: [{type: 'const_users', value: 0}], approval_type: 2, group_name: 'IT Group', meta: {}, default_template: 1, email_subject: 'Mail Subject', email_body: 'Mail Approval content'}], proceed_when: 1}]
      result = build_action_changes(node_changes)
      actual_result = { approval_group_template: [0, 1] }
      expect(result['1_send_approval_mail']).to eq(actual_result)
    end

    it 'change - Request for approval added for first time' do
      @module_type = :change
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      node_changes = [nil, {target: 'change', actions: [{name: 'send_approval_mail', value: [{type: 'user_data', value: @user.id}], approval_type: 1, group_name: 'IT Group', meta: {}}], proceed_when: 1}]
      result = build_action_changes(node_changes)
      actual_result = {approval_group_name: [nil, 'IT Group'], approval_type: [nil, '1'], mail_list: [nil, {cab_id: [], user_ids: [@user.id.to_s], user_list: [@user.name]}]}
      expect(result['1_send_approval_mail']).to eq(actual_result)
    end

    it 'update users' do
      @module_type = :change
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      node_changes = [{target: 'change', actions: [{name: 'send_approval_mail', value: [{type: 'user_data', value: 6284}, {type: 'cab_agents', value: 6288}, {type: 'cab_agents', value: 6291}, {type: 'cab_agents', value: 6279}], approval_type: 1, group_name: 'IT Group', meta: {cab_data: [4280]}}], proceed_when: 1}, {target: 'change', actions: [{name: 'send_approval_mail', value: [{type: 'user_data', value: 6285}, {type: 'cab_agents', value: 6288}, {type: 'cab_agents', value: 6279}], approval_type: 1, group_name: 'IT Group', meta: {cab_data: [4280]}}], proceed_when: 1}]
      result = build_action_changes(node_changes)
      actual_result = {mail_list: [{ cab_id: ['4280'], user_ids: %w[6284 6288 6291 6279], user_list: [], cab_name: []}, { cab_id: ['4280'], user_ids: %w[6285 6288 6279], user_list: [], cab_name: []}]}
      expect(result['1_send_approval_mail']).to eq(actual_result)
    end

    it 'update cab' do
      @module_type = :change
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      node_changes = [{target: 'change', actions: [{name: 'send_approval_mail', value: [{type: 'cab_agents', value: 6288}], approval_type: 1, group_name: 'IT Group', meta: {cab_data: [4280]}}], proceed_when: 1}, {target: 'change', actions: [{name: 'send_approval_mail', value: [{type: 'cab_agents', value: 6289}], approval_type: 1, group_name: 'IT Group', meta: {cab_data: [4281]}}], proceed_when: 1}]
      result = build_action_changes(node_changes)
      actual_result = {mail_list: [{cab_id: ['4280'], user_ids: ['6288'], user_list: [], cab_name: []}, {cab_id: ['4281'], user_ids: ['6289'], user_list: [], cab_name: []}]}
      expect(result['1_send_approval_mail']).to eq(actual_result)
    end

    it 'update approval group name for change' do
      @module_type = :change
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      node_changes = [{target: 'change', actions: [{name: 'send_approval_mail', value: [{type: 'cab_agents', value: 6289}], approval_type: 1, group_name: 'IT Group', meta: {cab_data: [4281]}}], proceed_when: 1}, {target: 'change', actions: [{name: 'send_approval_mail', value: [{type: 'cab_agents', value: 6289}], approval_type: 1, group_name: 'Information Technology group', meta: {cab_data: [4281]}}], proceed_when: 1}]
      result = build_action_changes(node_changes)
      actual_result = {approval_group_name: ['IT Group', 'Information Technology group']}
      expect(result['1_send_approval_mail']).to eq(actual_result)
    end
  end

  context 'approval_chain_rule' do
    it 'capture approval chain rule changes' do
      @module_type = :ticket
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      node_changes = [{target: 'ticket', actions: [{name: 'approval_chain_rule', value: '1'}]}, {target: 'ticket', actions: [{name: 'approval_chain_rule', value: '2'}]}]
      result = build_action_changes(node_changes)
      actual_result = %w[1 2]
      expect(result['1_approval_chain_rule']).to eq(actual_result)
    end

    it 'approval chain rule doesnt change' do
      @module_type = :ticket
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      node_changes = [{target: 'ticket', actions: [{name: 'approval_chain_rule', value: '1'}]}, {target: 'ticket', actions: [{name: 'approval_chain_rule', value: '1'}]}]
      result = build_action_changes(node_changes)
      expect(result['1_approval_chain_rule']).to be_nil
    end
  end

  context 'Asset Send Email To Changes' do
    before(:each) do
      @module_type = :configitem
      @user1 = add_test_agent
      @user2 = add_test_agent
      @user3 = add_test_agent
    end

    describe '#get_asset_send_email_to_changes' do
      it 'should return nil when old and new user IDs are the same' do
        old_action = { email_to: { user: [@user1.id.to_s, @user2.id.to_s] } }
        new_action = { email_to: { user: [@user1.id.to_s, @user2.id.to_s] } }
        result = get_asset_send_email_to_changes(old_action, new_action, :send_email_to)
        expect(result).to be_nil
      end

      it 'should return changes when user IDs are different' do
        old_action = { email_to: { user: [@user1.id.to_s] } }
        new_action = { email_to: { user: [@user1.id.to_s, @user2.id.to_s] } }
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with([@user1.id.to_s], :send_email_to).and_return(['user1@example.com'])
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with([@user1.id.to_s, @user2.id.to_s], :send_email_to).and_return(['user1@example.com', 'user2@example.com'])
        result = get_asset_send_email_to_changes(old_action, new_action, :send_email_to)
        expect(result).to eq({
          user: [[@user1.id.to_s], [@user1.id.to_s, @user2.id.to_s]],
          email_to: [['user1@example.com'], ['user1@example.com', 'user2@example.com']]
        })
      end

      it 'should handle empty user arrays' do
        old_action = { email_to: { user: [] } }
        new_action = { email_to: { user: [@user1.id.to_s] } }
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with([], :send_email_to).and_return([])
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with([@user1.id.to_s], :send_email_to).and_return(['user1@example.com'])
        result = get_asset_send_email_to_changes(old_action, new_action, :send_email_to)
        expect(result).to eq({
          user: [[], [@user1.id.to_s]],
          email_to: [[], ['user1@example.com']]
        })
      end

      it 'should handle nil email_to in old_action' do
        old_action = { email_to: nil }
        new_action = { email_to: { user: [@user1.id.to_s] } }
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with(nil, :send_email_to).and_return([])
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with([@user1.id.to_s], :send_email_to).and_return(['user1@example.com'])
        result = get_asset_send_email_to_changes(old_action, new_action, :send_email_to)
        expect(result).to eq({
          user: [nil, [@user1.id.to_s]],
          email_to: [[], ['user1@example.com']]
        })
      end

      it 'should handle nil email_to in new_action' do
        old_action = { email_to: { user: [@user1.id.to_s] } }
        new_action = { email_to: nil }
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with([@user1.id.to_s], :send_email_to).and_return(['user1@example.com'])
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with(nil, :send_email_to).and_return([])
        result = get_asset_send_email_to_changes(old_action, new_action, :send_email_to)
        expect(result).to eq({
          user: [[@user1.id.to_s], nil],
          email_to: [['user1@example.com'], []]
        })
      end

      it 'should handle both actions having nil email_to' do
        old_action = { email_to: nil }
        new_action = { email_to: nil }
        result = get_asset_send_email_to_changes(old_action, new_action, :send_email_to)
        expect(result).to be_nil
      end

      it 'should handle string format email_to data' do
        old_action = { email_to: "#{@user1.id},#{@user2.id}" }
        new_action = { email_to: "#{@user1.id},#{@user2.id},#{@user3.id}" }
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with([@user1.id.to_s, @user2.id.to_s], :send_email_to).and_return(['user1@example.com', 'user2@example.com'])
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with([@user1.id.to_s, @user2.id.to_s, @user3.id.to_s], :send_email_to).and_return(['user1@example.com', 'user2@example.com', 'user3@example.com'])
        result = get_asset_send_email_to_changes(old_action, new_action, :send_email_to)
        expect(result).to eq({
          user: [[@user1.id.to_s, @user2.id.to_s], [@user1.id.to_s, @user2.id.to_s, @user3.id.to_s]],
          email_to: [['user1@example.com', 'user2@example.com'], ['user1@example.com', 'user2@example.com', 'user3@example.com']]
        })
      end

      it 'should handle mixed string and hash formats' do
        old_action = { email_to: "#{@user1.id},#{@user2.id}" }
        new_action = { email_to: { user: [@user1.id.to_s, @user2.id.to_s, @user3.id.to_s] } }
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with([@user1.id.to_s, @user2.id.to_s], :send_email_to).and_return(['user1@example.com', 'user2@example.com'])
        allow_any_instance_of(Itil::WorkflowActionCentralMethods).to receive(:get_user_emails).with([@user1.id.to_s, @user2.id.to_s, @user3.id.to_s], :send_email_to).and_return(['user1@example.com', 'user2@example.com', 'user3@example.com'])
        result = get_asset_send_email_to_changes(old_action, new_action, :send_email_to)
        expect(result).to eq({
          user: [[@user1.id.to_s, @user2.id.to_s], [@user1.id.to_s, @user2.id.to_s, @user3.id.to_s]],
          email_to: [['user1@example.com', 'user2@example.com'], ['user1@example.com', 'user2@example.com', 'user3@example.com']]
        })
      end
    end

    describe '#get_user_ids_for_email' do
      it 'should handle hash format with user array' do
        data = { user: [@user1.id.to_s, @user2.id.to_s, @user3.id.to_s] }
        result = get_user_ids_for_email(data)
        expect(result).to eq([@user1.id.to_s, @user2.id.to_s, @user3.id.to_s])
      end

      it 'should handle hash format with empty user array' do
        data = { user: [] }
        result = get_user_ids_for_email(data)
        expect(result).to eq([])
      end

      it 'should handle hash format with nil user' do
        data = { user: nil }
        result = get_user_ids_for_email(data)
        expect(result).to be_nil
      end

      it 'should handle string format with comma-separated values' do
        data = "#{@user1.id},#{@user2.id},#{@user3.id}"
        result = get_user_ids_for_email(data)
        expect(result).to eq([@user1.id.to_s, @user2.id.to_s, @user3.id.to_s])
      end

      it 'should handle string format with single value' do
        data = @user1.id.to_s
        result = get_user_ids_for_email(data)
        expect(result).to eq([@user1.id.to_s])
      end

      it 'should handle string format with empty string' do
        data = ""
        result = get_user_ids_for_email(data)
        expect(result).to eq([])
      end

      it 'should handle nil data' do
        data = nil
        result = get_user_ids_for_email(data)
        expect(result).to be_nil
      end

      it 'should handle hash without user key' do
        data = { other_key: 'value' }
        result = get_user_ids_for_email(data)
        expect(result).to be_nil
      end

      it 'should handle hash with empty user key' do
        data = { user: [] }
        result = get_user_ids_for_email(data)
        expect(result).to eq([])
      end
    end
  end

  describe '#get_custom_field_changes field_name fallback logic' do
    before do
      @module_type = :ticket
      Account.current.make_current
    end

    let(:old_action) { { name: 'custom_field_test', value: 'old_value', field_type: 'custom_dropdown' } }
    let(:new_action) { { name: 'custom_field_test', value: 'new_value', field_type: 'custom_dropdown' } }
    let(:action_name) { 'custom_field_test' }

    context 'when changes[:field_name] is already set' do
      it 'does not overwrite existing field_name' do
        existing_field_name = 'Existing Field Name'
        allow(self).to receive(:custom_field_type_and_label_for_module).and_return(['custom_dropdown', existing_field_name])
        allow(self).to receive(:get_custom_field_type_for_module).and_return('custom_dropdown')
        allow(self).to receive(:get_custom_field_value_change).and_return({ value: %w[old_value new_value] })

        result, _field_type = get_custom_field_changes(old_action, new_action, action_name)

        expect(result[:field_name]).to eq(existing_field_name)
      end
    end

    context 'when changes[:field_name] is nil and field_type has a value' do
      it 'sets field_name to humanized field_type plus " field"' do
        allow(self).to receive(:custom_field_type_and_label_for_module).and_return(['custom_dropdown', nil])
        allow(self).to receive(:get_custom_field_type_for_module).and_return('custom_dropdown')
        allow(self).to receive(:get_custom_field_value_change).and_return({ value: %w[old_value new_value] })

        result, _field_type = get_custom_field_changes(old_action, new_action, action_name)

        expect(result[:field_name]).to eq('Dropdown field')
      end

      it 'handles field_type with underscores correctly' do
        allow(self).to receive(:custom_field_type_and_label_for_module).and_return(['custom_multi_select_dropdown', nil])
        allow(self).to receive(:get_custom_field_type_for_module).and_return('custom_multi_select_dropdown')
        allow(self).to receive(:get_custom_field_value_change).and_return({ value: %w[old_value new_value] })

        result, _field_type = get_custom_field_changes(old_action, new_action, action_name)

        expect(result[:field_name]).to eq('Multiselect field')
      end
    end

    context 'edge cases with different field_type formats' do
      it 'handles field_type with numbers' do
        allow(self).to receive(:custom_field_type_and_label_for_module).and_return(['custom_field_v2', nil])
        allow(self).to receive(:get_custom_field_type_for_module).and_return(nil)
        allow(self).to receive(:get_custom_field_value_change).and_return({ value: %w[old_value new_value] })

        result, _field_type = get_custom_field_changes(old_action, new_action, action_name)

        expect(result).to be_nil
      end
    end
  end

  describe '#get_nested_field_changes' do
    let(:old_action) do
      {
        field_type: 'nested_field',
        category_name: 'custom_nested_category',
        value: 'category 1',
        nested_rules: [{ name: 'custom_level2', value: 'subcategory 1' }]
      }
    end

    let(:new_action) do
      {
        field_type: 'nested_field',
        category_name: 'custom_nested_category',
        value: 'category 2',
        nested_rules: [{ name: 'custom_level2', value: 'subcategory 2' }]
      }
    end

    before do
      @module_type = :ticket
      allow(self).to receive(:get_nested_category_values).with(old_action, :value, :nested_rules).and_return(['category 1', 'subcategory 1'])
      allow(self).to receive(:get_nested_category_values).with(new_action, :value, :nested_rules).and_return(['category 2', 'subcategory 2'])
    end

    context 'when field_name is present after custom_field_type_and_label_for_module call' do
      it 'returns the field_name unchanged from deleted_field_label' do
        field_name = 'Nested Category Field'
        allow(self).to receive(:custom_field_type_and_label_for_module).and_return(['nested_field', field_name])

        result, category_name = get_nested_field_changes(old_action, new_action)

        expect(result[:field_name]).to eq(field_name)
        expect(result[:field_deleted]).to be_nil
        expect(result[:value]).to eq([['category 1', 'subcategory 1'], ['category 2', 'subcategory 2']])
        expect(category_name).to eq('custom_nested_field')
      end
    end

    context 'when field_name is blank after custom_field_type_and_label_for_module call' do
      before do
        allow(self).to receive(:custom_field_type_and_label_for_module).and_return(['nested_field', nil])
        allow(I18n).to receive(:t).with('admin.audit_log.fields.nested_field').and_return('Nested Field')
      end

      it 'sets field_deleted flag and returns localized field type from deleted_field_label' do
        result, category_name = get_nested_field_changes(old_action, new_action)

        expect(result[:field_name]).to eq('Nested Field')
        expect(result[:field_deleted]).to be(true)
        expect(result[:value]).to eq([['category 1', 'subcategory 1'], ['category 2', 'subcategory 2']])
        expect(category_name).to eq('custom_nested_field')
      end

      it 'handles different field types correctly' do
        old_action[:field_type] = 'custom_dropdown'
        new_action[:field_type] = 'custom_dropdown'
        allow(I18n).to receive(:t).with('admin.audit_log.fields.custom_dropdown').and_return('Dropdown Field')

        result, _category_name = get_nested_field_changes(old_action, new_action)

        expect(result[:field_name]).to eq('Dropdown Field')
        expect(result[:field_deleted]).to be(true)
      end
    end

    context 'when nested category values are the same' do
      it 'returns nil when no changes detected' do
        allow(self).to receive(:get_nested_category_values).with(old_action, :value, :nested_rules).and_return(['same_category'])
        allow(self).to receive(:get_nested_category_values).with(new_action, :value, :nested_rules).and_return(['same_category'])

        result = get_nested_field_changes(old_action, new_action)

        expect(result).to be_nil
      end
    end

    context 'when module_type is not supported for deleted field handling' do
      it 'returns field_name unchanged even when blank' do
        @module_type = :unsupported_module
        allow(self).to receive(:custom_field_type_and_label_for_module).and_return(['nested_field', nil])

        result, _category_name = get_nested_field_changes(old_action, new_action)

        expect(result[:field_name]).to be_nil
        expect(result[:field_deleted]).to be_nil
      end
    end
  end

  context 'er_subflow_list flag checks' do
    before do
      @module_type = :ticket
    end

    describe 'sanitize_params_for_email_based_actions with flag' do
      context 'when er_subflow_list flag is enabled' do
        before do
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
          Account.current.enable_er_subflow_list!
        end

        after do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'rejects subflow label patterns from user list in send_email_to action' do
          action = {
            name: 'send_email_to',
            email_to: { user: ['Input Data', 'S1', '123'] },
            readers: [
              { id: 'Input Data', fieldName: 'email_to', name: 'Requester Email' },
              { id: 'S1', fieldName: 'email_to', name: 'Subflow Output' }
            ]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to include('Requester Email')
          expect(action[:email_to][:user]).to include('Subflow Output')
          expect(action[:email_to][:user]).not_to include('Input Data')
          expect(action[:email_to][:user]).not_to include('S1')
          expect(action[:email_to][:user]).to include('123')
        end

        it 'handles multiple fields with subflow patterns' do
          action = {
            name: 'send_email_to',
            email_to: { user: ['Input Data', 'S1'] },
            email_cc: { user: ['S2'] },
            readers: [
              { id: 'Input Data', fieldName: 'email_to', name: 'Input Field' },
              { id: 'S1', fieldName: 'email_to', name: 'Subflow Field' },
              { id: 'S2', fieldName: 'email_cc', name: 'CC Field' }
            ]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to include('Input Field')
          expect(action[:email_to][:user]).to include('Subflow Field')
          expect(action[:email_cc][:user]).to include('CC Field')
        end
      end

      context 'when er_subflow_list flag is disabled' do
        before do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'does not reject subflow patterns when flag is disabled' do
          action = {
            name: 'send_email_to',
            email_to: { user: ['Input Data'] },
            readers: [
              { id: 'Input Data', fieldName: 'email_to', name: 'Requester Email' }
            ]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to include('Requester Email')
          expect(action[:email_to][:user]).not_to include('Input Data')
        end
      end
    end

    describe 'compare_field_values with flag' do
      context 'when er_subflow_list flag is enabled' do
        before do
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
          Account.current.enable_er_subflow_list!
        end

        after do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'sanitizes old and new actions when parent_type is input' do
          mock_workflow = double('workflow')
          mock_subflow_defs = double('subflow_defs')
          mock_subflow_def = double('subflow_def')

          allow(self).to receive(:workflow).and_return(mock_workflow)
          allow(mock_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
          allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)
          allow(mock_subflow_def).to receive(:input_data).and_return([{ key: 'field', label: 'Field Label' }, { key: 'field2', label: 'Field Label 2' }])

          # Test that sanitize_params is called when flag is enabled
          old_action = {
            name: 'priority',
            parent_type: 'input',
            value: '2',
            multilevel_label: 'Medium Priority'
          }
          new_action = {
            name: 'priority',
            parent_type: 'input',
            value: '3',
            multilevel_label: 'High Priority'
          }

          expect(self).to receive(:sanitize_params).with(old_action, 'input').and_return(old_action)
          expect(self).to receive(:sanitize_params).with(new_action, 'input').and_return(new_action)
          allow(self).to receive(:build_dropdown_changes).and_return({ id: %w[2 3], name: %w[Medium High] })

          result = compare_field_values(old_action, new_action, 1)

          expect(result).to be_a(Hash)
        end

        it 'sanitizes old and new actions when parent_type is subflow' do
          mock_workflow = double('workflow')
          mock_nodes = double('nodes')
          mock_subflows = double('subflows')
          mock_subflow_node = double('subflow_node')
          mock_node_mapping = double('node_mapping')
          mock_subflow_workflow = double('subflow_workflow')
          mock_subflow_defs = double('subflow_defs')
          mock_subflow_def = double('subflow_def', output_data: [{ key: 'output', label: 'Output Label' }])

          allow(self).to receive(:workflow).and_return(mock_workflow)
          allow(mock_workflow).to receive(:nodes).and_return(mock_nodes)
          allow(mock_nodes).to receive(:subflows).and_return(mock_subflows)
          allow(mock_subflows).to receive(:find_by).and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
          allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)

          old_action = {
            name: 'set_nested_fields',
            parent_type: 'subflow',
            parent_value: 'S1',
            value: 'output.nested',
            multilevel_key: 'Subflow Fields'
          }
          new_action = {
            name: 'set_nested_fields',
            parent_type: 'subflow',
            parent_value: 'S1',
            value: 'output.nested2',
            multilevel_key: 'Subflow Fields'
          }

          result = compare_field_values(old_action, new_action, 1)

          expect(result).to be_a(Hash)
        end
      end

      context 'when er_subflow_list flag is disabled' do
        before do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'does not sanitize params when flag is disabled' do
          # When flag is disabled, sanitize_params is not called, so workflow access won't happen for input/subflow parent types
          old_action = {
            name: 'priority',
            value: '2',
            field_type: 'default'
          }
          new_action = {
            name: 'priority',
            value: '3',
            field_type: 'default'
          }

          # Spy on sanitize_params to verify it's not called when flag is disabled
          allow(self).to receive(:sanitize_params).and_call_original
          allow(self).to receive(:build_dropdown_changes).and_return({ id: %w[2 3], name: %w[Medium High] })

          result = compare_field_values(old_action, new_action, 1)

          expect(result).to be_a(Hash)
          # sanitize_params should not be called when flag is disabled
          expect(self).not_to have_received(:sanitize_params)
        end
      end
    end

    describe 'compare_email_action_changes with flag (line 205)' do
      context 'when er_subflow_list flag is enabled' do
        before do
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
          Account.current.enable_er_subflow_list!
        end

        after do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'returns early with id and name when old_action value contains INPUT_DATA' do
          old_action = { value: 'Input Data.field', name: 'responder_id' }
          new_action = { value: '123', name: 'responder_id' }

          result = compare_email_action_changes(:responder_id, old_action, new_action)

          expect(result).to eq({ id: ['Input Data.field', '123'], name: ['Input Data.field', '123'] })
        end

        it 'returns early with id and name when new_action value contains INPUT_DATA' do
          old_action = { value: '456', name: 'user_id' }
          new_action = { value: 'Input Data.email', name: 'user_id' }

          result = compare_email_action_changes(:user_id, old_action, new_action)

          expect(result).to eq({ id: ['456', 'Input Data.email'], name: ['456', 'Input Data.email'] })
        end

        it 'returns early when both actions contain INPUT_DATA' do
          old_action = { value: 'Input Data.field1', name: 'owner_id' }
          new_action = { value: 'Input Data.field2', name: 'owner_id' }

          result = compare_email_action_changes(:owner_id, old_action, new_action)

          expect(result).to eq({ id: ['Input Data.field1', 'Input Data.field2'], name: ['Input Data.field1', 'Input Data.field2'] })
        end

        it 'works with other action names containing INPUT_DATA' do
          %i[agent_id group_id department_id location_id workspace_id].each do |action_name|
            old_action = { value: 'Input Data.test', name: action_name.to_s }
            new_action = { value: '999', name: action_name.to_s }

            result = compare_email_action_changes(action_name, old_action, new_action)

            expect(result).to eq({ id: ['Input Data.test', '999'], name: ['Input Data.test', '999'] })
          end
        end
      end

      context 'when er_subflow_list flag is disabled' do
        before do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'does not return early and processes normally' do
          old_action = { value: '123', name: 'responder_id' }
          new_action = { value: '456', name: 'responder_id' }

          allow(self).to receive(:get_field_changes).with('123', '456', :responder_id).and_return({ id: %w[123 456] })
          allow(self).to receive(:get_user_emails).with(['123'], :responder_id, old_action).and_return(['user123@example.com'])
          allow(self).to receive(:get_user_emails).with(['456'], :responder_id, new_action).and_return(['user456@example.com'])

          result = compare_email_action_changes(:responder_id, old_action, new_action)

          expect(result[:id]).to eq(%w[123 456])
          expect(result[:name]).to eq([['user123@example.com'], ['user456@example.com']])
        end
      end
    end

    describe 'get_change_send_approval_changes with flag (lines 367, 373)' do
      before do
        @module_type = :change
      end

      context 'when er_subflow_list flag is enabled' do
        before do
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
          Account.current.enable_er_subflow_list!
        end

        after do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'preprocesses old_user_ids when meta is nil' do
          old_action = {
            name: 'send_approval_mail',
            value: { user_data: ['Input Data.field', @user.id.to_s] },
            approval_type: '1',
            readers: [
              { value: 'Input Data.field', name: 'Dynamic User' }
            ]
          }
          new_action = {
            name: 'send_approval_mail',
            value: { user_data: [@user.id.to_s] },
            approval_type: '1'
          }

          allow(self).to receive(:preprocess_subflow_based_user_ids).and_call_original

          result = get_change_send_approval_changes(old_action, new_action, :send_approval_mail)

          expect(result).to be_a(Hash)
        end

        it 'preprocesses new_user_ids when meta is nil' do
          old_action = {
            name: 'send_approval_mail',
            value: { user_data: [@user.id.to_s] },
            approval_type: '1'
          }
          new_action = {
            name: 'send_approval_mail',
            value: { user_data: ['S1.output', @user.id.to_s] },
            approval_type: '1',
            readers: [
              { value: 'S1.output', name: 'Subflow User' }
            ]
          }

          allow(self).to receive(:preprocess_subflow_based_user_ids).and_call_original

          result = get_change_send_approval_changes(old_action, new_action, :send_approval_mail)

          expect(result).to be_a(Hash)
        end

        it 'preprocesses both old and new user_ids' do
          old_action = {
            name: 'send_approval_mail',
            value: { user_data: ['Input Data.field1'] },
            approval_type: '1',
            readers: [
              { value: 'Input Data.field1', name: 'User 1' }
            ]
          }
          new_action = {
            name: 'send_approval_mail',
            value: { user_data: ['Input Data.field2'] },
            approval_type: '1',
            readers: [
              { value: 'Input Data.field2', name: 'User 2' }
            ]
          }

          allow(self).to receive(:preprocess_subflow_based_user_ids).and_call_original

          result = get_change_send_approval_changes(old_action, new_action, :send_approval_mail)

          expect(result).to be_a(Hash)
        end
      end

      context 'when er_subflow_list flag is disabled' do
        before do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'does not preprocess user_ids when flag is disabled' do
          old_action = {
            name: 'send_approval_mail',
            value: { user_data: [@user.id.to_s] },
            approval_type: '1'
          }
          new_action = {
            name: 'send_approval_mail',
            value: { user_data: [@user.id.to_s] },
            approval_type: '3'
          }

          expect(self).not_to receive(:preprocess_subflow_based_user_ids)

          result = get_change_send_approval_changes(old_action, new_action, :send_approval_mail)

          expect(result).to be_a(Hash)
        end
      end
    end

    describe 'fetch_from_approval_v2 with flag (lines 435, 437)' do
      before do
        @module_type = :change
      end

      context 'when er_subflow_list flag is enabled' do
        before do
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
          Account.current.enable_er_subflow_list!
        end

        after do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'preprocesses action value with subflow references' do
          action = {
            name: 'send_approval_mail',
            value: [
              { type: 'const_users', value: '0' },
              { type: 'readers', value: 'Input Data.agent' },
              { type: 'user_data', value: @user.id }
            ],
            meta: { cab_data: [] },
            readers: [
              { value: 'Input Data.agent', name: 'Dynamic Agent' }
            ]
          }

          allow(self).to receive(:preprocess_subflow_based_user_ids).and_call_original

          _, user_ids = fetch_from_approval_v2(action)

          expect(user_ids).to include('0')
          expect(user_ids).to include(@user.id.to_s)
        end

        it 'includes readers type with INPUT_DATA pattern in user_ids' do
          action = {
            name: 'send_approval_mail',
            value: [
              { type: 'readers', value: 'Input Data.email' },
              { type: 'user_data', value: @user.id }
            ],
            meta: { cab_data: [] }
          }

          allow(self).to receive(:preprocess_subflow_based_user_ids).and_call_original

          _, user_ids = fetch_from_approval_v2(action)

          # The readers type with INPUT_DATA pattern is included because of the condition on line 437
          expect(user_ids).to include('Input Data.email')
          expect(user_ids).to include(@user.id.to_s)
        end

        it 'includes readers type with SUBFLOW_MULTILEVEL_LABEL_REGEX pattern' do
          action = {
            name: 'send_approval_mail',
            value: [
              { type: 'readers', value: 'S1.output.nested' },
              { type: 'cab_agents', value: @user.id }
            ],
            meta: { cab_data: ['123'] }
          }

          allow(self).to receive(:preprocess_subflow_based_user_ids).and_call_original

          _, user_ids = fetch_from_approval_v2(action)

          # The readers type with SUBFLOW_MULTILEVEL_LABEL_REGEX pattern is included
          expect(user_ids).to include('S1.output.nested')
          expect(user_ids).to include(@user.id.to_s)
        end

        it 'handles multiple readers types correctly' do
          action = {
            name: 'send_approval_mail',
            value: [
              { type: 'readers', value: 'Input Data.field1' },
              { type: 'readers', value: 'S1.field2' },
              { type: 'const_users', value: '0' }
            ],
            meta: { cab_data: [] }
          }

          allow(self).to receive(:preprocess_subflow_based_user_ids).and_call_original

          _, user_ids = fetch_from_approval_v2(action)

          # The readers type values are included as-is when flag is enabled
          expect(user_ids).to include('Input Data.field1')
          expect(user_ids).to include('S1.field2')
          expect(user_ids).to include('0')
        end
      end

      context 'when er_subflow_list flag is disabled' do
        before do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'does not preprocess or include readers type with subflow patterns' do
          action = {
            name: 'send_approval_mail',
            value: [
              { type: 'const_users', value: '0' },
              { type: 'user_data', value: @user.id }
            ],
            meta: { cab_data: [] }
          }

          expect(self).not_to receive(:preprocess_subflow_based_user_ids)

          _, user_ids = fetch_from_approval_v2(action)

          expect(user_ids).to include('0')
          expect(user_ids).to include(@user.id.to_s)
        end
      end
    end

    describe 'get_user_emails with flag (lines 498-502, 506)' do
      before do
        @module_type = :ticket
      end

      context 'when er_subflow_list flag is enabled' do
        before do
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
          Account.current.enable_er_subflow_list!
        end

        after do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'filters out subflow_based_users containing INPUT_DATA from user_ids' do
          users_list = ['123', '456', 'Input Data.field', '789']
          action_name = :send_email_to

          allow(self).to receive(:get_hash_based_on_field).and_return({})
          allow(self).to receive(:get_users_list).with(%w[123 456 789], action_name).and_return(['User 123', 'User 456', 'User 789'])
          allow(self).to receive(:lookup_data_present?).and_return(false)
          allow(self).to receive(:get_lookup_values).and_return([])
          allow(self).to receive(:fetch_lookup_values).and_return([])
          allow(self).to receive(:fetch_approval_lookup_values).and_return([])

          result = get_user_emails(users_list, action_name, nil)

          expect(result).to include('User 123')
          expect(result).to include('User 456')
          expect(result).to include('User 789')
          expect(result).to include('Input Data.field')
        end

        it 'filters out subflow_based_users containing dot notation' do
          users_list = %w[111 S1.output 222 S2.value]
          action_name = :send_approval_mail

          allow(self).to receive(:get_hash_based_on_field).and_return({})
          allow(self).to receive(:get_users_list).with(%w[111 222], action_name).and_return(['User 111', 'User 222'])
          allow(self).to receive(:lookup_data_present?).and_return(false)
          allow(self).to receive(:get_lookup_values).and_return([])
          allow(self).to receive(:fetch_lookup_values).and_return([])
          allow(self).to receive(:fetch_approval_lookup_values).and_return([])

          result = get_user_emails(users_list, action_name, nil)

          expect(result).to include('User 111')
          expect(result).to include('User 222')
          expect(result).to include('S1.output')
          expect(result).to include('S2.value')
        end

        it 'appends subflow_based_users to email_list' do
          users_list = ['100', 'Input Data.email', 'S1.field', '200']
          action_name = :send_email_to

          allow(self).to receive(:get_hash_based_on_field).and_return({})
          allow(self).to receive(:get_users_list).with(%w[100 200], action_name).and_return(['User 100', 'User 200'])
          allow(self).to receive(:lookup_data_present?).and_return(false)
          allow(self).to receive(:get_lookup_values).and_return([])
          allow(self).to receive(:fetch_lookup_values).and_return([])
          allow(self).to receive(:fetch_approval_lookup_values).and_return([])

          result = get_user_emails(users_list, action_name, nil)

          expect(result).to include('User 100')
          expect(result).to include('User 200')
          expect(result).to include('Input Data.email')
          expect(result).to include('S1.field')
        end

        it 'handles mixed integer and string user_ids with subflow references' do
          users_list = [100, 200, 'S1.output', 'Input Data.email']
          action_name = :send_approval_mail

          allow(self).to receive(:get_hash_based_on_field).and_return({})
          allow(self).to receive(:get_users_list).with([100, 200], action_name).and_return(['User 100', 'User 200'])
          allow(self).to receive(:lookup_data_present?).and_return(false)
          allow(self).to receive(:get_lookup_values).and_return([])
          allow(self).to receive(:fetch_lookup_values).and_return([])
          allow(self).to receive(:fetch_approval_lookup_values).and_return([])

          result = get_user_emails(users_list, action_name, nil)

          expect(result).to include('User 100')
          expect(result).to include('User 200')
          expect(result).to include('S1.output')
          expect(result).to include('Input Data.email')
        end

        it 'filters subflow_based_users only when they are strings' do
          users_list = [10, 'Input Data.test', 20]
          action_name = :add_watcher

          allow(self).to receive(:get_hash_based_on_field).and_return({})
          allow(self).to receive(:get_users_list).with([10, 20], action_name).and_return(['User 10', 'User 20'])
          allow(self).to receive(:lookup_data_present?).and_return(false)
          allow(self).to receive(:get_lookup_values).and_return([])
          allow(self).to receive(:fetch_lookup_values).and_return([])
          allow(self).to receive(:fetch_approval_lookup_values).and_return([])

          result = get_user_emails(users_list, action_name, nil)

          expect(result).to include('User 10')
          expect(result).to include('User 20')
          expect(result).to include('Input Data.test')
        end
      end

      context 'when er_subflow_list flag is disabled' do
        before do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'does not filter subflow_based_users when flag is disabled' do
          users_list = [10, 20, 30]
          action_name = :send_email_to

          allow(self).to receive(:get_hash_based_on_field).and_return({})
          allow(self).to receive(:get_users_list).with([10, 20, 30], action_name).and_return(['User 10', 'User 20', 'User 30'])
          allow(self).to receive(:lookup_data_present?).and_return(false)
          allow(self).to receive(:get_lookup_values).and_return([])
          allow(self).to receive(:fetch_lookup_values).and_return([])
          allow(self).to receive(:fetch_approval_lookup_values).and_return([])

          result = get_user_emails(users_list, action_name, nil)

          expect(result).to eq(['User 10', 'User 20', 'User 30'])
        end

        it 'processes users normally without subflow filtering' do
          users_list = %w[123 456]
          action_name = :send_approval_mail

          allow(self).to receive(:get_hash_based_on_field).and_return({})
          allow(self).to receive(:get_users_list).with(%w[123 456], action_name).and_return(['Agent 123', 'Agent 456'])
          allow(self).to receive(:lookup_data_present?).and_return(false)
          allow(self).to receive(:get_lookup_values).and_return([])
          allow(self).to receive(:fetch_lookup_values).and_return([])
          allow(self).to receive(:fetch_approval_lookup_values).and_return([])

          result = get_user_emails(users_list, action_name, nil)

          expect(result).to include('Agent 123')
          expect(result).to include('Agent 456')
        end
      end
    end
  end

  context 'Subflow and Input Data Handling' do
    let(:mock_workflow) { double('workflow') }
    let(:mock_nodes) { double('nodes') }
    let(:mock_subflows) { double('subflows') }
    let(:mock_subflow_node) { double('subflow_node') }
    let(:mock_node_mapping) { double('node_mapping') }
    let(:mock_subflow_workflow) { double('subflow_workflow') }
    let(:mock_subflow_defs) { double('subflow_defs') }
    let(:mock_subflow_def) { double('subflow_def') }

    before do
      @module_type = :ticket
      allow(self).to receive(:workflow).and_return(mock_workflow)
    end

    describe '#get_sanitized_action_value' do
      context 'when action is not set_nested_fields' do
        it 'returns multilevel_label' do
          action = { name: 'some_action', multilevel_label: 'Test Label' }
          result = get_sanitized_action_value(action)
          expect(result).to eq('Test Label')
        end
      end

      context 'when action is set_nested_fields with subflow parent_type' do
        it 'returns formatted label from subflow output_data' do
          action = {
            name: 'set_nested_fields',
            parent_type: 'subflow',
            parent_value: 'S1',
            value: 'field_key.nested',
            multilevel_key: 'Subflow Fields'
          }

          output_data = [{ key: 'field_key', label: 'Field Label' }]

          allow(mock_workflow).to receive(:nodes).and_return(mock_nodes)
          allow(mock_nodes).to receive(:subflows).and_return(mock_subflows)
          allow(mock_subflows).to receive(:find_by).with(wf_node: 'S1').and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
          allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)
          allow(mock_subflow_def).to receive(:output_data).and_return(output_data)

          result = get_sanitized_action_value(action)
          expect(result).to eq('Subflow Fields.Field Label')
        end
      end

      context 'when action is set_nested_fields with input parent_type' do
        it 'returns formatted label from workflow input_data' do
          action = {
            name: 'set_nested_fields',
            parent_type: 'input',
            value: 'input_field.nested',
            multilevel_key: 'Input Fields'
          }

          input_data = [{ key: 'input_field', label: 'Input Field Label' }]

          allow(mock_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
          allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = get_sanitized_action_value(action)
          expect(result).to eq('Input Fields.Input Field Label')
        end
      end
    end

    describe '#sanitize_params_for_email_based_actions' do
      context 'when action is send_email_to' do
        it 'processes readers with INPUT_DATA and updates user list' do
          action = {
            name: 'send_email_to',
            email_to: { user: ['Input Data', '123'] },
            readers: [
              { id: 'Input Data', fieldName: 'email_to', name: 'Requester Email' }
            ]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to include('Requester Email')
          expect(action[:email_to][:user]).not_to include('Input Data')
        end

        it 'processes readers with SUBFLOW_LABEL_REGEX pattern' do
          action = {
            name: 'send_email_to',
            email_to: { user: %w[S1 456] },
            readers: [
              { id: 'S1', fieldName: 'email_to', name: 'Subflow Output Email' }
            ]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to include('Subflow Output Email')
          expect(action[:email_to][:user]).not_to include('S1')
        end

        it 'handles multiple readers for same field' do
          action = {
            name: 'send_email_to',
            email_to: { user: ['Input Data', 'S2'] },
            readers: [
              { id: 'Input Data', fieldName: 'email_to', name: 'Requester' },
              { id: 'S2', fieldName: 'email_to', name: 'Approver' }
            ]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to include('Requester')
          expect(action[:email_to][:user]).to include('Approver')
        end

        it 'skips readers that do not match INPUT_DATA or SUBFLOW_LABEL_REGEX' do
          action = {
            name: 'send_email_to',
            email_to: { user: %w[123 456] },
            readers: [
              { id: '123', fieldName: 'email_to', name: 'Regular User' }
            ]
          }

          original_users = action[:email_to][:user].dup
          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to eq(original_users)
        end
      end

      context 'when action is send_email_to_agent' do
        it 'replaces INPUT_DATA with reader name' do
          action = {
            name: 'send_email_to_agent',
            email_to: 'Input Data',
            readers: [{ name: 'Agent from Input' }]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to]).to eq('Agent from Input')
        end

        it 'replaces SUBFLOW_LABEL_REGEX with reader name' do
          action = {
            name: 'send_email_to_agent',
            email_to: 'S5',
            readers: [{ name: 'Agent from Subflow' }]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to]).to eq('Agent from Subflow')
        end

        it 'does not modify email_to when not INPUT_DATA or subflow' do
          action = {
            name: 'send_email_to_agent',
            email_to: 'agent@example.com',
            readers: []
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to]).to eq('agent@example.com')
        end
      end

      context 'when action is send_email_to_group' do
        it 'replaces INPUT_DATA with reader name' do
          action = {
            name: 'send_email_to_group',
            email_to: 'Input Data',
            readers: [{ name: 'IT Support Group' }]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to]).to eq('IT Support Group')
        end

        it 'replaces SUBFLOW_LABEL_REGEX with reader name' do
          action = {
            name: 'send_email_to_group',
            email_to: 'S3',
            readers: [{ name: 'Escalation Group' }]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to]).to eq('Escalation Group')
        end
      end
    end

    describe '#sanitize_params_for_add_watcher' do
      context 'when value is an array' do
        it 'replaces INPUT_DATA reader values with names' do
          action = {
            name: 'add_watcher',
            value: ['Input Data', '123'],
            readers: [
              { id: 'Input Data', value: 'Input Data', name: 'Manager from Input' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('Manager from Input')
          expect(action[:value]).not_to include('Input Data')
          expect(action[:value]).to include('123')
        end

        it 'replaces subflow reader values with names' do
          action = {
            name: 'add_watcher',
            value: %w[watcher_s1 456],
            readers: [
              { id: 'watcher_s1', parent: 'subflow', value: 'watcher_s1', name: 'Watcher from Subflow' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('Watcher from Subflow')
          expect(action[:value]).not_to include('watcher_s1')
        end

        it 'handles multiple readers' do
          action = {
            name: 'add_watcher',
            value: ['Input Data', 'subflow_1', '789'],
            readers: [
              { id: 'Input Data', value: 'Input Data', name: 'Input Watcher' },
              { id: 'subflow_1', parent: 'subflow', value: 'subflow_1', name: 'Subflow Watcher' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('Input Watcher')
          expect(action[:value]).to include('Subflow Watcher')
          expect(action[:value]).to include('789')
        end
      end

      context 'when value is not an array' do
        it 'replaces single INPUT_DATA value with name' do
          action = {
            name: 'add_watcher',
            value: 'Input Data',
            readers: [
              { id: 'Input Data', value: 'Input Data', name: 'Single Watcher' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to eq('Single Watcher')
        end

        it 'replaces single subflow value with name' do
          action = {
            name: 'add_watcher',
            value: 'subflow_val',
            readers: [
              { id: 'subflow_val', parent: 'subflow', value: 'subflow_val', name: 'Subflow Single' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to eq('Subflow Single')
        end
      end

      context 'line 56: reader[:id].eql?(INPUT_DATA) || reader[:parent].eql?("subflow")' do
        it 'processes reader when id equals INPUT_DATA (first condition true)' do
          action = {
            name: 'add_watcher',
            value: ['input_ref'],
            readers: [
              { id: 'Input Data', value: 'input_ref', name: 'From Input Data', parent: nil }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('From Input Data')
          expect(action[:value]).not_to include('input_ref')
        end

        it 'processes reader when parent equals "subflow" (second condition true)' do
          action = {
            name: 'add_watcher',
            value: ['s1_ref'],
            readers: [
              { id: 'other_id', value: 's1_ref', name: 'From Subflow', parent: 'subflow' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('From Subflow')
          expect(action[:value]).not_to include('s1_ref')
        end

        it 'processes reader when both conditions are true' do
          action = {
            name: 'add_watcher',
            value: ['both_ref'],
            readers: [
              { id: 'Input Data', value: 'both_ref', name: 'Both Conditions', parent: 'subflow' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('Both Conditions')
          expect(action[:value]).not_to include('both_ref')
        end

        it 'skips reader when neither condition is true' do
          action = {
            name: 'add_watcher',
            value: %w[normal_id 123],
            readers: [
              { id: 'normal_id', value: 'normal_id', name: 'Regular Reader', parent: 'input' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('normal_id')
          expect(action[:value]).not_to include('Regular Reader')
        end

        it 'skips reader when id is not INPUT_DATA and parent is nil' do
          action = {
            name: 'add_watcher',
            value: %w[456 789],
            readers: [
              { id: '456', value: '456', name: 'Should Not Replace', parent: nil }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('456')
          expect(action[:value]).not_to include('Should Not Replace')
        end

        it 'skips reader when parent is "input" instead of "subflow"' do
          action = {
            name: 'add_watcher',
            value: ['ref1'],
            readers: [
              { id: 'ref1', value: 'ref1', name: 'Input Parent', parent: 'input' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('ref1')
          expect(action[:value]).not_to include('Input Parent')
        end

        it 'processes multiple readers with mixed conditions' do
          action = {
            name: 'add_watcher',
            value: %w[input_ref subflow_ref normal_ref],
            readers: [
              { id: 'Input Data', value: 'input_ref', name: 'Input', parent: nil },
              { id: 'other', value: 'subflow_ref', name: 'Subflow', parent: 'subflow' },
              { id: 'normal', value: 'normal_ref', name: 'Normal', parent: 'input' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('Input')
          expect(action[:value]).to include('Subflow')
          expect(action[:value]).to include('normal_ref')
          expect(action[:value]).not_to include('input_ref')
          expect(action[:value]).not_to include('subflow_ref')
          expect(action[:value]).not_to include('Normal')
        end
      end
    end

    describe '#sanitize_params' do
      it 'returns action unchanged when action is empty' do
        action = {}
        result = sanitize_params(action, nil)
        expect(result).to eq({})
      end

      it 'calls sanitize_params_for_email_based_actions for send_email_to' do
        action = {
          name: 'send_email_to',
          email_to: { user: ['Input Data'] },
          readers: [{ id: 'Input Data', fieldName: 'email_to', name: 'Test' }]
        }

        expect(self).to receive(:sanitize_params_for_email_based_actions).with(action)
        sanitize_params(action, nil)
      end

      it 'calls sanitize_params_for_email_based_actions for send_email_to_agent' do
        action = {
          name: 'send_email_to_agent',
          email_to: 'Input Data',
          readers: [{ name: 'Agent' }]
        }

        expect(self).to receive(:sanitize_params_for_email_based_actions).with(action)
        sanitize_params(action, nil)
      end

      it 'calls sanitize_params_for_email_based_actions for send_email_to_group' do
        action = {
          name: 'send_email_to_group',
          email_to: 'S1',
          readers: [{ name: 'Group' }]
        }

        expect(self).to receive(:sanitize_params_for_email_based_actions).with(action)
        sanitize_params(action, nil)
      end

      it 'calls sanitize_params_for_add_watcher for add_watcher' do
        action = {
          name: 'add_watcher',
          value: ['Input Data'],
          readers: [{ id: 'Input Data', value: 'Input Data', name: 'Watcher' }]
        }

        expect(self).to receive(:sanitize_params_for_add_watcher).with(action)
        sanitize_params(action, nil)
      end

      it 'does not call sanitize_params_for_add_watcher when readers key is absent for add_watcher' do
        action = {
          name: 'add_watcher',
          value: %w[123 456]
        }

        expect(self).not_to receive(:sanitize_params_for_add_watcher)
        result = sanitize_params(action, nil)
        expect(result).to eq(action)
      end

      it 'calls get_sanitized_action_value for input parent_type_value' do
        action = {
          name: 'set_nested_fields',
          multilevel_label: 'Test',
          value: 'original_value'
        }

        allow(self).to receive(:get_sanitized_action_value).with(action).and_return('Sanitized Value')
        result = sanitize_params(action, 'input')

        expect(result[:value]).to eq('Sanitized Value')
      end

      it 'calls get_sanitized_action_value for subflow parent_type_value' do
        action = {
          name: 'some_action',
          multilevel_label: 'Label',
          value: 'value'
        }

        allow(self).to receive(:get_sanitized_action_value).with(action).and_return('Subflow Value')
        result = sanitize_params(action, 'subflow')

        expect(result[:value]).to eq('Subflow Value')
      end

      it 'does not call sanitization methods when readers key is absent' do
        action = { name: 'send_email_to', email_to: { user: [] } }

        expect(self).not_to receive(:sanitize_params_for_email_based_actions)
        sanitize_params(action, nil)
      end

      it 'does not modify action when no conditions match' do
        action = { name: 'some_other_action', value: 'test' }
        result = sanitize_params(action, nil)

        expect(result).to eq(action)
      end
    end

    describe '#get_user_emails with subflow-based users' do
      before do
        @module_type = :ticket
        # Enable the flags required for subflow list functionality
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'filters string subflow_based_users containing INPUT_DATA' do
        users_list = ['123', '456', 'Input Data.field', '789']
        action_name = :send_email_to

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with(%w[123 456 789], action_name).and_return(['User 123', 'User 456', 'User 789'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to include('User 123')
        expect(result).to include('User 456')
        expect(result).to include('User 789')
        expect(result).to include('Input Data.field')
      end

      it 'filters string subflow_based_users containing dot notation' do
        users_list = %w[111 S1.output 222 S2.value]
        action_name = :send_approval_mail

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with(%w[111 222], action_name).and_return(['User 111', 'User 222'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to include('User 111')
        expect(result).to include('User 222')
        expect(result).to include('S1.output')
        expect(result).to include('S2.value')
      end

      it 'separates regular string user_ids from subflow_based_users' do
        users_list = ['100', '200', 'Input Data.email', 'S5.field']
        action_name = :send_email_to

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with(%w[100 200], action_name).and_return(['User 100', 'User 200'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to include('User 100')
        expect(result).to include('User 200')
        expect(result).to include('Input Data.email')
        expect(result).to include('S5.field')
      end

      it 'handles integer user_ids without errors' do
        users_list = [123, 456, 'Input Data.field', 789]
        action_name = :send_email_to

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with([123, 456, 789], action_name).and_return(['User 123', 'User 456', 'User 789'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to include('User 123')
        expect(result).to include('User 456')
        expect(result).to include('User 789')
        expect(result).to include('Input Data.field')
      end

      it 'handles mixed integer and string user_ids with subflow references' do
        users_list = [100, 200, 'S1.output', 'Input Data.email']
        action_name = :send_approval_mail

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with([100, 200], action_name).and_return(['User 100', 'User 200'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to include('User 100')
        expect(result).to include('User 200')
        expect(result).to include('S1.output')
        expect(result).to include('Input Data.email')
      end

      it 'handles only integer user_ids without subflow references' do
        users_list = [10, 20, 30]
        action_name = :send_email_to

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with([10, 20, 30], action_name).and_return(['User 10', 'User 20', 'User 30'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to eq(['User 10', 'User 20', 'User 30'])
      end
    end

    describe '#compare_email_action_changes - line 203 coverage' do
      before do
        @module_type = :ticket
      end

      context 'line 203: early return when value contains INPUT_DATA' do
        before do
          # Enable the flags required for subflow list functionality
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
          Account.current.enable_er_subflow_list!
        end

        after do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'returns early when old_action[:value] is string containing INPUT_DATA' do
          old_action = { value: 'Input Data', name: 'responder_id' }
          new_action = { value: '123', name: 'responder_id' }

          result = compare_email_action_changes(:responder_id, old_action, new_action)

          expect(result).to eq({ id: ['Input Data', '123'], name: ['Input Data', '123'] })
        end

        it 'returns early when new_action[:value] is string containing INPUT_DATA' do
          old_action = { value: '456', name: 'user_id' }
          new_action = { value: 'Input Data', name: 'user_id' }

          result = compare_email_action_changes(:user_id, old_action, new_action)

          expect(result).to eq({ id: ['456', 'Input Data'], name: ['456', 'Input Data'] })
        end

        it 'returns early when both actions contain INPUT_DATA' do
          old_action = { value: 'Input Data.field1', name: 'owner_id' }
          new_action = { value: 'Input Data.field2', name: 'owner_id' }

          result = compare_email_action_changes(:owner_id, old_action, new_action)

          expect(result).to eq({ id: ['Input Data.field1', 'Input Data.field2'], name: ['Input Data.field1', 'Input Data.field2'] })
        end

        it 'returns early when old_action[:value] is array containing INPUT_DATA' do
          old_action = { value: ['Input Data', '123'], name: 'agent_id' }
          new_action = { value: ['456'], name: 'agent_id' }

          result = compare_email_action_changes(:agent_id, old_action, new_action)

          expect(result).to eq({ id: [['Input Data', '123'], ['456']], name: [['Input Data', '123'], ['456']] })
        end

        it 'returns early when new_action[:value] is array containing INPUT_DATA' do
          old_action = { value: ['789'], name: 'group_id' }
          new_action = { value: ['111', 'Input Data'], name: 'group_id' }

          result = compare_email_action_changes(:group_id, old_action, new_action)

          expect(result).to eq({ id: [['789'], ['111', 'Input Data']], name: [['789'], ['111', 'Input Data']] })
        end

        it 'does not return early when value is integer (does not respond_to include?)' do
          old_action = { value: 123, name: 'department_id' }
          new_action = { value: 456, name: 'department_id' }

          allow(self).to receive(:get_field_changes).with(123, 456, :department_id).and_return({ id: [123, 456] })

          result = compare_email_action_changes(:department_id, old_action, new_action)

          expect(result).to eq({ id: [123, 456] })
        end

        it 'does not return early when value does not contain INPUT_DATA' do
          old_action = { value: 'S1.output', name: 'location_id' }
          new_action = { value: 'S2.output', name: 'location_id' }

          allow(self).to receive(:get_field_changes).with('S1.output', 'S2.output', :location_id).and_return({ id: ['S1.output', 'S2.output'] })

          result = compare_email_action_changes(:location_id, old_action, new_action)

          expect(result).to eq({ id: %w[S1.output S2.output] })
        end

        it 'handles responder_id specifically with lookup_data fallback' do
          old_action = { value: nil, lookup_data: 'lf_field_1', name: 'responder_id' }
          new_action = { value: nil, lookup_data: 'lf_field_2', name: 'responder_id' }

          allow(self).to receive(:get_field_changes).and_return({ id: [nil, nil] })
          allow(self).to receive(:get_user_emails).with(['lf_field_1'], :responder_id, old_action).and_return(['Agent 1'])
          allow(self).to receive(:get_user_emails).with(['lf_field_2'], :responder_id, new_action).and_return(['Agent 2'])

          result = compare_email_action_changes(:responder_id, old_action, new_action)

          expect(result).to eq({ id: %w[lf_field_1 lf_field_2], name: [['Agent 1'], ['Agent 2']] })
        end

        it 'handles owner_id specifically with lookup_data fallback' do
          old_action = { value: 100, lookup_data: nil, name: 'owner_id' }
          new_action = { value: 200, lookup_data: nil, name: 'owner_id' }

          allow(self).to receive(:get_field_changes).and_return({ id: [100, 200] })
          allow(self).to receive(:get_user_emails).with([100], :owner_id, old_action).and_return(['Owner 1'])
          allow(self).to receive(:get_user_emails).with([200], :owner_id, new_action).and_return(['Owner 2'])

          result = compare_email_action_changes(:owner_id, old_action, new_action)

          expect(result).to eq({ id: [100, 200], name: [['Owner 1'], ['Owner 2']] })
        end

        it 'handles workspace_id normally without special processing' do
          old_action = { value: 10, name: 'workspace_id' }
          new_action = { value: 20, name: 'workspace_id' }

          allow(self).to receive(:get_field_changes).with(10, 20, :workspace_id).and_return({ id: [10, 20], name: ['Workspace 1', 'Workspace 2'] })

          result = compare_email_action_changes(:workspace_id, old_action, new_action)

          expect(result).to eq({ id: [10, 20], name: ['Workspace 1', 'Workspace 2'] })
        end
      end

      context 'respond_to?(:include?) check in line 203' do
        it 'safely handles nil values' do
          old_action = { value: nil, name: 'responder_id' }
          new_action = { value: '123', name: 'responder_id' }

          allow(self).to receive(:get_field_changes).with(nil, '123', :responder_id).and_return({ id: [nil, '123'] })
          allow(self).to receive(:get_user_emails).with([], :responder_id, old_action).and_return([])
          allow(self).to receive(:get_user_emails).with(['123'], :responder_id, new_action).and_return(['Agent 123'])

          result = compare_email_action_changes(:responder_id, old_action, new_action)

          expect(result).to eq({ id: [nil, '123'], name: [[], ['Agent 123']] })
        end

        it 'safely handles hash values without include? method' do
          old_action = { value: { id: 1 }, name: 'user_id' }
          new_action = { value: { id: 2 }, name: 'user_id' }

          allow(self).to receive(:get_field_changes).with({ id: 1 }, { id: 2 }, :user_id).and_return({ id: [{ id: 1 }, { id: 2 }] })

          result = compare_email_action_changes(:user_id, old_action, new_action)

          expect(result).to eq({ id: [{ id: 1 }, { id: 2 }] })
        end

        it 'processes string values that do not contain INPUT_DATA' do
          old_action = { value: 'custom_field', name: 'agent_id' }
          new_action = { value: 'another_field', name: 'agent_id' }

          allow(self).to receive(:get_field_changes).with('custom_field', 'another_field', :agent_id).and_return({ id: %w[custom_field another_field] })

          result = compare_email_action_changes(:agent_id, old_action, new_action)

          expect(result).to eq({ id: %w[custom_field another_field] })
        end
      end
    end
  end
end
