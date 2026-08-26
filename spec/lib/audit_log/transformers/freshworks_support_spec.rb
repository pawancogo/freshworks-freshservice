# frozen_string_literal: true
require 'spec_helper'
describe AuditLog::Transformers::FreshworksSupport do
  shared_examples :freshworks_support_transformer do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'freshworks_support', 'input', "#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'freshworks_support', 'output', "#{action}.json"))) }

    it 'should match the transformation' do
      freshworks_support_transformer = described_class.new(case_inputs.deep_symbolize_keys!)
      actual_result = freshworks_support_transformer.transform_description
      expect(actual_result).to match_array(expected_result)
    end
  end

  describe 'create' do
    new_const = AuditLog::Transformers::FreshworksSupport::FW_SUPPORT_CREATE_ATTRIBUTES.dup << :dummy
    AuditLog::Transformers::FreshworksSupport.const_set('FW_SUPPORT_CREATE_ATTRIBUTES', new_const)
    it_behaves_like :freshworks_support_transformer, 'create_freshworks_access'
  end

  describe 'update' do
    it_behaves_like :freshworks_support_transformer, 'revoke_freshworks_access'
    it_behaves_like :freshworks_support_transformer, 'expire_freshworks_access'
    it_behaves_like :freshworks_support_transformer, 'grant_freshworks_access'
    it_behaves_like :freshworks_support_transformer, 'invalid_role_configuration_update'
    it_behaves_like :freshworks_support_transformer, 'empty_role_configuration_update'
  end

  describe 'update#role' do
    new_const = AuditLog::Transformers::FreshworksSupport::FW_SUPPORT_UPDATE_ATTRIBUTES.dup << :dummy
    AuditLog::Transformers::FreshworksSupport.const_set('FW_SUPPORT_UPDATE_ATTRIBUTES', new_const)
    it_behaves_like :freshworks_support_transformer, 'role_configuration_update'
    it_behaves_like :freshworks_support_transformer, 'deleted_role_configuration_update'
  end

  describe '#object_name' do
    it 'returns the translated object name' do
      entry = {
        account_id: "#{@account.id}",
        content: { type: :freshworkssupport }
      }
      expect(described_class.new(entry, {}).send(:object_name)).to eq('Agents')
    end
  end

  it "should return the freshworks support label as 'Freshworks Support' for a freshworks agent" do
    fw_agent = add_agent(@account, { agent_type: Agent::FRESHWORKS_AGENT_TYPE })
    dummy_entry = {
      timestamp: 1517297949312,
      action: 'create',
      actor: {name: "#{fw_agent.name}", id: "#{fw_agent.id}", type: '0'},
      account_id: "#{@account.id}",
      content: {
        type: 'freshworkssupport',
        properties: {
          actor: { name: 'Arihant' },
          account_wide_role_ids: [1],
          id: 14,
          access_end_date: '2025-07-10T14:30:00+05:30',
          active: true
        },
        changes: { access_end_date: [nil, '2025-07-10T14:30:00+05:30'], active: [false, true] }
      }
    }
    allow_any_instance_of(User).to receive(:find_by).and_return(fw_agent)
    allow_any_instance_of(AuditLog::Transformers::Base).to receive(:transform_description).and_return(['Granted access to this account for Freshworks support agents till <strong>10 Jul 2025 at 02:30 PM</strong>'])
    value = AuditLog::Transformers::FreshworksSupport.new(dummy_entry, { freshworks_agent_ids: @account.agents.freshworks_support_agents.pluck(:user_id) }).transform
    expect(value[:actor_name]).to eq(fw_agent.name)
    expect(value[:actor_id]).to eq(fw_agent.id.to_s)
    expect(value[:freshworks_support_label]).to eq(I18n.t('js_translations.fw_support_agent.title'))
  end
end
