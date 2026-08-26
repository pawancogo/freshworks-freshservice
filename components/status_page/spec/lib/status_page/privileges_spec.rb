# frozen_string_literal: true
require 'spec_helper'

RSpec.describe StatusPage::Privileges, type: :serviceobject do
  include UsersHelper
  include RolesHelper
  include GroupHelper
  include WorkspaceHelper

  let(:account) do
    @account.make_current
  end

  before do
    allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
  end

  describe 'privileges for esm account' do
    before(:each) do
      @account = Account.current
      @account.reload
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
    end

    let(:wg) do
      create_group(@account, workspace_id: @primary_ws.display_id)
    end

    shared_examples 'esm_privileges' do |privileges, expected_value|
      it "should return #{expected_value} for ESM account when user has #{privileges} privileges when flag is enabled" do
        test_role = create_role(privilege_list: privileges)
        ws_info = {
          role: test_role.id,
          workspace_info: [
            { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [wg.id], roles: [{ role_id: test_role.id }] }
          ],
          workspace_id: @primary_ws.display_id
        }
        user = add_test_esm_agent(@account, ws_info)
        StatusPage::Privileges.for(user).each do |privilege|
          check = privilege[:workspace_id].eql?(@primary_ws.display_id) ? expected_value : '0'
          expect(privilege[:privileges]).to eq(check)
        end
      ensure
        user.try(:destroy)
        test_role.try(:destroy)
      end
    end

    it_behaves_like 'esm_privileges', [], '0'
    it_behaves_like 'esm_privileges', %w[manage_status_page_configs manage_status_page_incidents delete_status_page_incidents], '14'
    it_behaves_like 'esm_privileges', %w[manage_status_page_configs delete_status_page_incidents], '12'
    it_behaves_like 'esm_privileges', %w[manage_status_page_configs manage_status_page_incidents], '10'
    it_behaves_like 'esm_privileges', %w[manage_status_page_incidents delete_status_page_incidents], '6'
    it_behaves_like 'esm_privileges', %w[view_changes manage_change_lifecycle], '96'
    it_behaves_like 'esm_privileges', %w[manage_status_page_incidents], '2'
    it_behaves_like 'esm_privileges', %w[delete_status_page_incidents], '4'
    it_behaves_like 'esm_privileges', %w[manage_status_page_configs], '8'
    it_behaves_like 'esm_privileges', %w[view_changes], '32'
    it_behaves_like 'esm_privileges', %w[manage_change_lifecycle], '64'
    it_behaves_like 'esm_privileges', %w[upsert_change_status_page_maintenances], '2048'
    it_behaves_like 'esm_privileges', %w[delete_change_status_page_maintenances], '4096'
    it_behaves_like 'esm_privileges', %w[upsert_status_page_maintenances], '8192'
    it_behaves_like 'esm_privileges', %w[delete_status_page_maintenances], '16384'
    it_behaves_like 'esm_privileges', %w[upsert_status_page_maintenances delete_status_page_maintenances], '24576'
    it_behaves_like 'esm_privileges', %w[upsert_change_status_page_maintenances delete_change_status_page_maintenances], '6144'
    it_behaves_like 'esm_privileges', %w[manage_status_page_configs upsert_status_page_maintenances], '8200'
    it_behaves_like 'esm_privileges', %w[manage_status_page_configs delete_status_page_maintenances], '16392'
    it_behaves_like 'esm_privileges', %w[manage_status_page_configs upsert_change_status_page_maintenances], '2056'
    it_behaves_like 'esm_privileges', %w[manage_status_page_configs delete_change_status_page_maintenances], '4104'
    it_behaves_like 'esm_privileges', %w[manage_status_page_configs manage_status_page_incidents delete_status_page_incidents upsert_status_page_maintenances], '8206'
    it_behaves_like 'esm_privileges', %w[manage_status_page_configs manage_status_page_incidents delete_status_page_incidents delete_status_page_maintenances], '16398'
    it_behaves_like 'esm_privileges', %w[view_changes manage_change_lifecycle upsert_change_status_page_maintenances], '2144'
    it_behaves_like 'esm_privileges', %w[view_changes manage_change_lifecycle delete_change_status_page_maintenances], '4192'
  end
end
