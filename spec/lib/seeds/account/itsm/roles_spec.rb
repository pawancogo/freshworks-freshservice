# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Account::Itsm::Roles, type: :model do
  context 'when current account is a cloned account' do
    before do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
    end

    it 'does not seed roles' do
      expect(RoleUpdateService).not_to receive(:new)
      described_class.call
    end
  end

  context 'when current account is not a cloned account' do
    it 'seeds roles' do
      expect(RoleUpdateService).to receive(:new).at_least(:once).and_call_original
      allow_any_instance_of(RoleUpdateService).to receive(:call)
      described_class.call
    end
  end

  context 'executive insights role filtering' do
    let(:ei_name) { Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME }
    let(:roles_seeded) { [] }

    around do |example|
      ei = [ei_name, Itil::RolesConstants::EXECUTIVE_INSIGHTS, '', Itil::RolesConstants::EXECUTIVE_INSIGHTS_REPORT_PRIVILEGES, Role::ROLE_TYPES[:data]]
      fresh = Helpdesk::Roles::OTHER_DEFAULT_ESM_ROLES.reject { |r| r[0] == ei_name } + [ei]
      Helpdesk::Roles::OTHER_DEFAULT_ESM_ROLES.replace(fresh)
      example.run
    end

    before do
      [RoleCreateService, RoleUpdateService].each do |svc|
        allow(svc).to receive(:new) { |a| roles_seeded << a.dig(:role_params, :name); instance_double(svc, call: true) }
      end
    end

    it 'includes Executive Insights role when flag is enabled' do
      allow(Account.current).to receive(:er_executive_role?).and_return(true)
      described_class.call
      expect(roles_seeded).to include(ei_name)
    end

    it 'excludes Executive Insights role when flag is disabled' do
      allow(Account.current).to receive(:er_executive_role?).and_return(false)
      described_class.call
      expect(roles_seeded).not_to include(ei_name)
    end
  end
end
