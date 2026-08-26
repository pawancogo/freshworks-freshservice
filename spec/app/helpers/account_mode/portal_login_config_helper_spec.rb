# frozen_string_literal: true
require 'spec_helper'
RSpec.describe AccountMode::PortalLoginConfigHelper, type: :helper do
  let(:host) { Class.new { include AccountMode::PortalLoginConfigHelper }.new }
  let(:valid_group1) do
    { described_class::ITSM_LOGIN_KEY_ANY => [{ described_class::ITSM_LOGIN_KEY_NAME => described_class::ITSM_LOGIN_HELPDESK_AGENT_RULE_NAME, described_class::ITSM_LOGIN_KEY_VALUE => described_class::ITSM_LOGIN_AGENT_ENABLED_VALUE, described_class::ITSM_LOGIN_KEY_OPERATOR => described_class::ITSM_LOGIN_OPERATOR_IS, described_class::ITSM_LOGIN_KEY_EVALUATE_ON => described_class::ITSM_LOGIN_EVALUATE_ON_USER }], described_class::ITSM_LOGIN_KEY_GROUP_META => { described_class::ITSM_LOGIN_KEY_RESTRICT_EDIT => true, described_class::ITSM_LOGIN_KEY_DISABLE_REMOVE_GROUP => true } }
  end
  describe '#build_itsm_login_config' do
    it 'embeds the department id in the ITSM rule tree' do
      tree = host.send(:build_itsm_login_config, 42)
      dept_rule = tree.dig(described_class::ITSM_LOGIN_KEY_ANY, 1, described_class::ITSM_LOGIN_KEY_ALL, 0)
      expect(dept_rule[described_class::ITSM_LOGIN_KEY_NAME]).to eq(described_class::ITSM_TO_MSP_DEPARTMENT_RULE_NAME); expect(dept_rule[described_class::ITSM_LOGIN_KEY_OPERATOR]).to eq(described_class::ITSM_TO_MSP_DEPARTMENT_INCLUDES_OPERATOR)
      expect(dept_rule[described_class::ITSM_LOGIN_KEY_VALUE]).to eq([42]); expect(dept_rule[described_class::ITSM_LOGIN_KEY_EVALUATE_ON]).to eq(described_class::ITSM_LOGIN_EVALUATE_ON_USER)
    end
    it 'coerces an array of department ids to integers in the rule value' do
      tree = host.send(:build_itsm_login_config, [3, 4])
      dept_rule = tree.dig(described_class::ITSM_LOGIN_KEY_ANY, 1, described_class::ITSM_LOGIN_KEY_ALL, 0)
      expect(dept_rule[described_class::ITSM_LOGIN_KEY_VALUE]).to eq([3, 4])
    end
  end
  describe '#get_department_from_login_configs' do
    let(:tree) { JSON.parse(host.send(:build_itsm_login_config, 7).to_json) }
    it 'returns nil for blank config' do
      expect(host.send(:get_department_from_login_configs, nil)).to be_nil; expect(host.send(:get_department_from_login_configs, [])).to be_nil
    end
    it 'returns nil for non-blank config that is not a Hash (unless config.is_a?(Hash))' do
      expect(host.send(:get_department_from_login_configs, ['nonblank'])).to be_nil
    end
    it 'extracts the department id from the default ITSM tree' do
      expect(host.send(:get_department_from_login_configs, tree)).to eq(7)
    end
    it 'reads the alternate any-group branch when present' do
      cfg = { described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ANY => [{ described_class::ITSM_LOGIN_KEY_NAME => described_class::ITSM_TO_MSP_DEPARTMENT_RULE_NAME, described_class::ITSM_LOGIN_KEY_OPERATOR => described_class::ITSM_TO_MSP_DEPARTMENT_INCLUDES_OPERATOR, described_class::ITSM_LOGIN_KEY_VALUE => [99], described_class::ITSM_LOGIN_KEY_EVALUATE_ON => described_class::ITSM_LOGIN_EVALUATE_ON_USER }] }] }
      expect(host.send(:get_department_from_login_configs, cfg)).to eq(99)
    end
    it 'returns nil when both dig paths yield no value (return nil if value.nil?)' do
      expect(host.send(:get_department_from_login_configs, { described_class::ITSM_LOGIN_KEY_ANY => [valid_group1] })).to be_nil
    end
    it 'returns nil when department value array has a nil first id (return nil if id.nil?)' do
      cfg = { described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [{ described_class::ITSM_LOGIN_KEY_NAME => described_class::ITSM_TO_MSP_DEPARTMENT_RULE_NAME, described_class::ITSM_LOGIN_KEY_OPERATOR => described_class::ITSM_TO_MSP_DEPARTMENT_INCLUDES_OPERATOR, described_class::ITSM_LOGIN_KEY_VALUE => [nil], described_class::ITSM_LOGIN_KEY_EVALUATE_ON => described_class::ITSM_LOGIN_EVALUATE_ON_USER }] }] }
      expect(host.send(:get_department_from_login_configs, cfg)).to be_nil
    end
    it 'rescues TypeError and returns nil' do
      cfg = { 'x' => 1 }
      allow(cfg).to receive(:dig).and_raise(TypeError, 'bad dig'); allow(Rails.logger).to receive(:info)
      expect(host.send(:get_department_from_login_configs, cfg)).to be_nil
    end
    it 'rescues TypeError from value.first and returns nil' do
      allow(Rails.logger).to receive(:info)
      value_array = [999]
      allow(value_array).to receive(:first).and_raise(TypeError, 'bad first')
      cfg = { described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [{ described_class::ITSM_LOGIN_KEY_NAME => described_class::ITSM_TO_MSP_DEPARTMENT_RULE_NAME, described_class::ITSM_LOGIN_KEY_OPERATOR => described_class::ITSM_TO_MSP_DEPARTMENT_INCLUDES_OPERATOR, described_class::ITSM_LOGIN_KEY_VALUE => value_array, described_class::ITSM_LOGIN_KEY_EVALUATE_ON => described_class::ITSM_LOGIN_EVALUATE_ON_USER }] }] }
      expect(host.send(:get_department_from_login_configs, cfg)).to be_nil
    end
  end
  describe '#valid_itsm_portal_login_config?' do
    let(:tree) { JSON.parse(host.send(:build_itsm_login_config, 5).to_json) }
    let(:valid_dept_rule) do
      { described_class::ITSM_LOGIN_KEY_NAME => described_class::ITSM_TO_MSP_DEPARTMENT_RULE_NAME, described_class::ITSM_LOGIN_KEY_OPERATOR => described_class::ITSM_TO_MSP_DEPARTMENT_INCLUDES_OPERATOR, described_class::ITSM_LOGIN_KEY_VALUE => [5], described_class::ITSM_LOGIN_KEY_EVALUATE_ON => described_class::ITSM_LOGIN_EVALUATE_ON_USER }
    end
    def lc_for(config)
      instance_double(Portal::LoginConfig, blank?: false, login_type_all?: false, login_configs: config)
    end
    it 'returns true for a matching specific config (all branch in group2)' do
      lc = instance_double(Portal::LoginConfig, login_configs: tree, login_type_all?: false, blank?: false)
      expect(host.send(:valid_itsm_portal_login_config?, lc)).to be true
    end
    it 'returns true when group2 uses the any branch (group2[all] falsy)' do
      config = { described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ANY => [valid_dept_rule] }] }
      expect(host.send(:valid_itsm_portal_login_config?, lc_for(config))).to be true
    end
    it 'returns false when login_config is blank or login type is all' do
      expect(host.send(:valid_itsm_portal_login_config?, nil)).to be false; expect(host.send(:valid_itsm_portal_login_config?, instance_double(Portal::LoginConfig, blank?: true, login_type_all?: false, login_configs: tree))).to be false; expect(host.send(:valid_itsm_portal_login_config?, instance_double(Portal::LoginConfig, blank?: false, login_type_all?: true, login_configs: tree))).to be false
    end
    it 'returns false when login_configs is not a Hash' do
      expect(host.send(:valid_itsm_portal_login_config?, instance_double(Portal::LoginConfig, blank?: false, login_type_all?: false, login_configs: 'not-json'))).to be false
    end
    it 'returns false when any key is missing or any is not an Array' do
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({}))).to be false; expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => 'nope' }))).to be false
    end
    it 'returns false when any array size is not 2' do
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1] }))).to be false
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, valid_group1, valid_group1] }))).to be false
    end
    it 'returns false when group1 shape is invalid' do
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [1, { described_class::ITSM_LOGIN_KEY_ALL => [valid_dept_rule] }] }))).to be false
      g1_no_any = valid_group1.except(described_class::ITSM_LOGIN_KEY_ANY)
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [g1_no_any, { described_class::ITSM_LOGIN_KEY_ALL => [valid_dept_rule] }] }))).to be false
      g1_bad_any = valid_group1.merge(described_class::ITSM_LOGIN_KEY_ANY => 'x')
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [g1_bad_any, { described_class::ITSM_LOGIN_KEY_ALL => [valid_dept_rule] }] }))).to be false
      g1_two_conds = valid_group1.merge(described_class::ITSM_LOGIN_KEY_ANY => valid_group1[described_class::ITSM_LOGIN_KEY_ANY] * 2)
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [g1_two_conds, { described_class::ITSM_LOGIN_KEY_ALL => [valid_dept_rule] }] }))).to be false
    end
    it 'returns false when helpdesk_agent condition does not match' do
      g1 = valid_group1.deep_dup
      g1[described_class::ITSM_LOGIN_KEY_ANY][0] = g1[described_class::ITSM_LOGIN_KEY_ANY][0].merge(described_class::ITSM_LOGIN_KEY_NAME => 'other')
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [g1, { described_class::ITSM_LOGIN_KEY_ALL => [valid_dept_rule] }] }))).to be false
    end
    it 'returns false when group_meta is missing or invalid' do
      g1 = valid_group1.except(described_class::ITSM_LOGIN_KEY_GROUP_META)
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [g1, { described_class::ITSM_LOGIN_KEY_ALL => [valid_dept_rule] }] }))).to be false
      g1 = valid_group1.merge(described_class::ITSM_LOGIN_KEY_GROUP_META => 'x')
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [g1, { described_class::ITSM_LOGIN_KEY_ALL => [valid_dept_rule] }] }))).to be false
      g1 = valid_group1.deep_dup
      g1[described_class::ITSM_LOGIN_KEY_GROUP_META] = { described_class::ITSM_LOGIN_KEY_RESTRICT_EDIT => true }
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [g1, { described_class::ITSM_LOGIN_KEY_ALL => [valid_dept_rule] }] }))).to be false
    end
    it 'returns false when group2 is not a Hash' do
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, []] }))).to be false
    end
    it 'returns false when group2 rule array is missing or wrong size (r unset)' do
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => 'x' }] }))).to be false
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [] }] }))).to be false
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [valid_dept_rule, valid_dept_rule] }] }))).to be false
    end
    it 'returns false when department rule hash fails final validation' do
      bad = valid_dept_rule.merge(described_class::ITSM_LOGIN_KEY_NAME => 'wrong')
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [bad] }] }))).to be false
      bad = valid_dept_rule.merge(described_class::ITSM_LOGIN_KEY_OPERATOR => 'eq')
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [bad] }] }))).to be false
      bad = valid_dept_rule.merge(described_class::ITSM_LOGIN_KEY_EVALUATE_ON => 'ticket')
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [bad] }] }))).to be false
      bad = valid_dept_rule.except(described_class::ITSM_LOGIN_KEY_VALUE)
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [bad] }] }))).to be false
      bad = valid_dept_rule.merge(described_class::ITSM_LOGIN_KEY_VALUE => '5')
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [bad] }] }))).to be false
      bad = valid_dept_rule.merge(described_class::ITSM_LOGIN_KEY_VALUE => [])
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [bad] }] }))).to be false
      bad = valid_dept_rule.merge(described_class::ITSM_LOGIN_KEY_VALUE => [1, 2])
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [bad] }] }))).to be false
      bad = valid_dept_rule.merge(described_class::ITSM_LOGIN_KEY_VALUE => ['5'])
      expect(host.send(:valid_itsm_portal_login_config?, lc_for({ described_class::ITSM_LOGIN_KEY_ANY => [valid_group1, { described_class::ITSM_LOGIN_KEY_ALL => [bad] }] }))).to be false
    end
    it 'returns false when the JSON shape does not match (legacy example)' do
      expect(host.send(:valid_itsm_portal_login_config?, instance_double(Portal::LoginConfig, blank?: false, login_type_all?: false, login_configs: { described_class::ITSM_LOGIN_KEY_ANY => [] }))).to be false
    end
    it 'returns false when the department rule is malformed (legacy example)' do
      bad_tree = JSON.parse(host.send(:build_itsm_login_config, 5).to_json)
      bad_tree[described_class::ITSM_LOGIN_KEY_ANY][1][described_class::ITSM_LOGIN_KEY_ALL][0][described_class::ITSM_LOGIN_KEY_VALUE] = [1, 2]
      expect(host.send(:valid_itsm_portal_login_config?, instance_double(Portal::LoginConfig, blank?: false, login_type_all?: false, login_configs: bad_tree))).to be false
    end
  end
end
