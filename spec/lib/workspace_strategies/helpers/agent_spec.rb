# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::Agent do
  let(:agent_helper) { described_class }

  describe '#allowed_keys' do
    it '#should return allowed_keys' do
      expect(agent_helper.send(:allowed_keys)).to eq(%i(email_domain_validation portal_url_for_export agent_export_subject from_email_for_agent_export admin_notification_additional_params admin_notification_file_name employee_validation workspace_ids_to_map export_agents_additional_params email_config_for_user_activation import_allowed_field? client_by_strategy field_validation_for_client_required workspace_user_attributes reporting_manager_validation admin_notification_subject additional_params_for_agent_create preload_model freddy_copilot_validation gamification_feature_validation workspaces_field_required? redirection_url sole_group_leader_workspace_ids agent_email_domain_validation freshworks_support_mode_validation role_types bound_identifier wf_responder_id_scope agent_visible_workspace_ids duplicate_role_id?))
    end
  end

  describe '#itsm_preload_model' do
    it '#should return user model only' do
      expect(agent_helper.send(:itsm_preload_model)).to eq([:user])
    end
  end

  describe '#msp_preload_model' do
    it '#should return user & member_workspaces model' do
      expect(agent_helper.send(:msp_preload_model)).to eq([user: [:member_workspaces]])
    end
  end

  describe '#msp_portal_url_for_export' do
    it '#should return portal url of msp client' do
      allow_any_instance_of(User).to receive(:client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:portal).and_return(Portal.new)
      allow_any_instance_of(Portal).to receive(:portal_url).and_return('test.freshservice.com')
      expect(agent_helper.send(:msp_portal_url_for_export, 'test.freshservice.com', User.new)).to eq('test.freshservice.com')
    end
  end

  describe '#msp_agent_export_subject' do
    it '#should return agent export subject of msp client' do
      allow_any_instance_of(Workspace).to receive(:portal).and_return(Portal.new(name: 'test'))
      expect(agent_helper.send(:msp_agent_export_subject, { client: Workspace.new })).to eq('Export of agents is successful in test')
    end

    it '#should return agent export subject of msp client when portal is nil' do
      allow_any_instance_of(Workspace).to receive(:portal).and_return(nil)
      expect(agent_helper.send(:msp_agent_export_subject, { client: Workspace.new })).to eq('Export of agents is successful in ')
    end

    it '#should return agent export subject of msp client when portal is nil' do
      expect(agent_helper.send(:msp_agent_export_subject, { client: nil })).to eq('Export of agents is successful in ')
    end

    it '#should return agent export subject of msp client when portal name is nil' do
      allow_any_instance_of(Workspace).to receive(:portal).and_return(Portal.new)
      expect(agent_helper.send(:msp_agent_export_subject, { client: Workspace.new })).to eq('Export of agents is successful in ')
    end
  end

  describe '#msp_from_email_for_agent_export' do
    it '#should return from_email of msp client for agent export' do
      allow_any_instance_of(Account).to receive(:msp_client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(EmailConfig.new)
      allow_any_instance_of(EmailConfig).to receive(:get_friendly_email).and_return('test@check.com')
      expect(agent_helper.send(:msp_from_email_for_agent_export)).to eq('test@check.com')
    end

    it '#should return from_email of global client for agent export when msp client does not have primary email config' do
      workspace = Workspace.new
      allow_any_instance_of(Account).to receive(:msp_client).and_return(workspace)
      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(workspace)
      allow(workspace).to receive(:primary_email_config).and_return(nil, EmailConfig.new)
      allow_any_instance_of(EmailConfig).to receive(:get_friendly_email).and_return('test@check.com')
      expect(agent_helper.send(:msp_from_email_for_agent_export)).to eq('test@check.com')
    end

    it '#should return nil for from_email if both global client and msp client does not have primary email config' do
      allow_any_instance_of(Account).to receive(:msp_client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(nil)
      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(nil)
      expect(agent_helper.send(:msp_from_email_for_agent_export)).to eq(nil)
    end
  end

  describe '#msp_admin_notification_additional_params' do
    it '#should return admin notification additional params when portal is nil' do
      allow_any_instance_of(User).to receive(:client).and_return(Workspace.new(name: 'test'))
      allow_any_instance_of(Workspace).to receive(:portal).and_return(nil)
      expect(agent_helper.send(:msp_admin_notification_additional_params, User.new)).to eq({ portal_name: nil, portal_url: nil, client_name: 'test' })
    end

    it '#should return admin notification additional params' do
      allow_any_instance_of(User).to receive(:client).and_return(Workspace.new(name: 'test'))
      allow_any_instance_of(Workspace).to receive(:portal).and_return(Portal.new(name: 'test', portal_url: 'test.freshservice.com'))
      expect(agent_helper.send(:msp_admin_notification_additional_params, User.new)).to eq({ portal_name: 'test', portal_url: 'test.freshservice.com', client_name: 'test' })
    end

    it '#should return empty hash for admin notification additional params when user client is nil' do
      allow_any_instance_of(User).to receive(:client).and_return(nil)
      expect(agent_helper.send(:msp_admin_notification_additional_params, User.new)).to eq({})
    end
  end

  describe '#msp_employee_validation' do
    it '#should return employee validation as false for agent create' do
      allow_any_instance_of(User).to receive(:agent?).and_return(true)
      expect(agent_helper.send(:msp_employee_validation, User.new, Account.new)).to eq(false)
    end

    it '#should return employee validation as false for agent create when user is a requester and freshid_v2_restricted_requester flag is enabled' do
      allow_any_instance_of(User).to receive(:agent?).and_return(false)
      allow_any_instance_of(User).to receive(:customer?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_v2_restricted_requester?).and_return(true)
      expect(agent_helper.send(:msp_employee_validation, User.new, Account.new)).to eq(false)
    end

    it '#should return employee validation as false for agent create when user is a requester and freshid_phase3_enabled, msp_enabled flag is true' do
      allow_any_instance_of(User).to receive(:agent?).and_return(false)
      allow_any_instance_of(User).to receive(:customer?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_phase3_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      expect(agent_helper.send(:msp_employee_validation, User.new, Account.new)).to eq(false)
    end

    it '#should return employee validation as false for agent create when user is a requester and freshid_phase3_enabled, multi_account_msp_enabled flag is true' do
      allow_any_instance_of(User).to receive(:agent?).and_return(false)
      allow_any_instance_of(User).to receive(:customer?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_phase3_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:multi_account_msp_enabled?).and_return(true)
      expect(agent_helper.send(:msp_employee_validation, User.new, Account.new)).to eq(false)
    end

    it '#should return employee validation as false for agent create and requester create' do
      expect(agent_helper.send(:msp_employee_validation, User.new, Account.new)).to eq(false)
    end
  end

  describe '#itsm_employee_validation' do
    it '#should return employee validation as false for requester create when freshid_v2_restricted_requester is true' do
      allow_any_instance_of(User).to receive(:customer?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_v2_restricted_requester?).and_return(true)
      expect(agent_helper.send(:itsm_employee_validation, User.new, Account.new)).to eq(false)
    end

    it '#should return employee validation as true for agent create' do
      allow_any_instance_of(User).to receive(:customer?).and_return(false)
      expect(agent_helper.send(:itsm_employee_validation, User.new, Account.new)).to eq(true)
    end
  end

  describe '#msp_workspace_ids_to_map' do
    it '#should return workspace ids associated with user' do
      allow_any_instance_of(User).to receive(:workspace_users).and_return([WorkspaceUser.new(workspace_id: 3)])
      workspaces_relation = double('workspaces_relation')
      allow(workspaces_relation).to receive(:where).with(display_id: [3]).and_return(workspaces_relation)
      allow(workspaces_relation).to receive(:map).and_return([1])
      allow_any_instance_of(Account).to receive(:workspaces).and_return(workspaces_relation)
      expect(agent_helper.send(:msp_workspace_ids_to_map, User.new, Account.new)).to eq(["1"])
    end

    it '#should return nil for when no workspace associated with user' do
      allow_any_instance_of(User).to receive(:workspace_users).and_return([WorkspaceUser.new(workspace_id: 3)])
      workspaces_relation = double('workspaces_relation')
      allow(workspaces_relation).to receive(:where).with(display_id: [3]).and_return(workspaces_relation)
      allow(workspaces_relation).to receive(:map).and_return([])
      allow_any_instance_of(Account).to receive(:workspaces).and_return(workspaces_relation)
      expect(agent_helper.send(:msp_workspace_ids_to_map, User.new, Account.new)).to eq(nil)
    end
  end

  describe '#msp_export_agents_additional_params' do
    it '#should return client details for export' do
      allow_any_instance_of(User).to receive(:client).and_return('test')
      expect(agent_helper.send(:msp_export_agents_additional_params, User.new)).to eq({ client: 'test' })
    end
  end

  describe '#msp_email_config_for_user_activation' do
    it '#should return msp client email config for user activation' do
      allow_any_instance_of(Account).to receive(:msp_client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(EmailConfig.new)
      result = agent_helper.send(:msp_email_config_for_user_activation, EmailConfig.new)
      expect(result).to be_an_instance_of(EmailConfig)
    end

    it '#should return global client email config for user activation when msp client does not have primary email config' do
      workspace = Workspace.new
      allow_any_instance_of(Account).to receive(:msp_client).and_return(workspace)
      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(workspace)
      allow(workspace).to receive(:primary_email_config).and_return(nil, EmailConfig.new)
      result = agent_helper.send(:msp_email_config_for_user_activation, EmailConfig.new)
      expect(result).to be_an_instance_of(EmailConfig)
    end

    it '#should return nil if msp client email config is not present and global workspace not have primary email config' do
      allow_any_instance_of(Account).to receive(:msp_client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(nil)
      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(nil)
      result = agent_helper.send(:msp_email_config_for_user_activation, EmailConfig.new)
      expect(result).to eq(nil)
    end
  end

  describe '#msp_field_validation_for_client_required' do
    it '#should return true for msp account validation' do
      expect(agent_helper.send(:msp_field_validation_for_client_required)).to eq(true)
    end
  end

  describe '#itsm_freddy_copilot_validation' do
    context 'when enterprise_migration_addon present' do
      it 'validation passed' do
        allow_any_instance_of(Account).to receive(:pro_enterprise_migration_addon?).and_return(true)
        expect(agent_helper.send(:itsm_freddy_copilot_validation, Account.current)).to eq(true)
      end
    end

    context 'when enterprise_migration_addon not present' do
      context 'when freddy copilot addon is present' do
        it 'validation passed' do
          allow_any_instance_of(Account).to receive(:pro_enterprise_migration_addon?).and_return(false)
          allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
          expect(agent_helper.send(:itsm_freddy_copilot_validation, Account.current)).to eq(true)
        end
      end

      context 'when freddy copilot addon is not present' do
        it 'validation fails' do
          allow_any_instance_of(Account).to receive(:pro_enterprise_migration_addon?).and_return(false)
          allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
          expect(agent_helper.send(:itsm_freddy_copilot_validation, Account.current)).to eq(false)
        end
      end
    end
  end

  describe '#msp_reporting_manager_validation' do
    it '#should return true for msp client reporting manager' do
      allow_any_instance_of(Account).to receive(:msp_client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:workspace_users).and_return([WorkspaceUser.new(user_id: '1')])
      expect(agent_helper.send(:msp_reporting_manager_validation, 1)).to eq(true)
    end

    it '#should return false for msp client reporting manager when giving user who is not part of msp client' do
      allow_any_instance_of(Account).to receive(:msp_client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:workspace_users).and_return([WorkspaceUser.new(user_id: '2')])
      expect(agent_helper.send(:msp_reporting_manager_validation, 1)).to eq(false)
    end
  end

  describe '#itsm_reporting_manager_validation' do
    it '#should return false for reporting manager who is not part of the account' do
      expect(agent_helper.send(:itsm_reporting_manager_validation, Faker::Number.number(digits: 4))).to eq(false)
    end
  end

  describe '#itsm_freshworks_support_mode_validation' do
    it '#should return true for itsm freshworks support mode' do
      @account.enable_er_fw_support_mode!
      expect(agent_helper.send(:itsm_freshworks_support_mode_validation, Account.current)).to eq(true)
      @account.clear_er_fw_support_mode!
    end
  end

  describe '#msp_redirection_url' do
    it '#should return requester client path for msp account' do
      expect(agent_helper.send(:msp_redirection_url, User.new(id: 1), '/itil/requesters/1')).to eq('/a/clients/3?current_tab=contacts&selected_item=1')
    end
  end

  describe '#msp_sole_group_leader_workspace_ids' do
    it '#should return global workspace display id 1' do
      expect(agent_helper.send(:msp_sole_group_leader_workspace_ids, [2])).to eq(1)
    end
  end

  describe '#msp_agent_email_domain_validation' do
    it '#should return email domain validation failed array' do
      allow_any_instance_of(Users::Helper).to receive(:find_client_based_on_email_domain).and_return(false)
      expect(agent_helper.send(:msp_agent_email_domain_validation, ['abc@dfg.com'])).to eq(['abc@dfg.com'])
    end
  end

  describe '#msp_freshworks_support_mode_validation' do
    it '#should return false for msp freshworks support mode' do
      expect(agent_helper.send(:msp_freshworks_support_mode_validation, Account.current)).to eq(false)
    end
  end

  describe '#msp_agent_email_domain_validation' do
    it '#should return empty array after email domain validation' do
      allow_any_instance_of(Users::Helper).to receive(:find_client_based_on_email_domain).and_return(true)
      expect(agent_helper.send(:msp_agent_email_domain_validation, ['abc@dfg.com'])).to eq([])
    end
  end
end
