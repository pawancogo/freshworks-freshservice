# frozen_string_literal: true
require 'rails_helper'

RSpec.describe InsightsPrivilegeMigration do
  include RolesHelper

  context 'when account is not eligile for migration' do
    it 'makes no changes' do
      insights_migration = InsightsPrivilegeMigration.new
      allow_any_instance_of(InsightsPrivilegeMigration).to receive(:insights_migration_required?).and_return(false)
      insights_migration.call
      expect(insights_migration.instance_variable_get(:@migrated_roles)).to eq([])
    end
  end

  context 'when account is eligible for migration' do
    context 'when analytics view tickets permission not present' do
      it 'skip the role for migration' do
        allow_any_instance_of(InsightsPrivilegeMigration).to receive(:insights_migration_required?).and_return(true)
        custom_role_with_insights = create_role({ name: 'restricted change edit role', privilege_list: [:create_changes, :delete_changes, :admin_tasks, :ai_freddy_insights] } )
        allow_any_instance_of(InsightsPrivilegeMigration).to receive(:default_supervisor_roles_ids).and_return([])
        allow_any_instance_of(InsightsPrivilegeMigration).to receive(:custom_roles_ids).and_return([custom_role_with_insights.id])
        insights_migration = InsightsPrivilegeMigration.new
        insights_migration.call
        expect(insights_migration.instance_variable_get(:@migrated_roles)).to eq([])
      end
    end

    context 'when insights priviledge not exist for role' do
      it 'updates only roles missing the insight privilege' do
        allow_any_instance_of(Account).to receive(:freddy_insights_feature?).and_return(true)
        allow(FreddyConfigs).to receive(:freddy_insights?).and_return(true)
        InsightsPrivilegeMigration.new.call
        supervisor_role = Account.current.roles.find_by(name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME)
        expect(supervisor_role.abilities).to include(:ai_freddy_insights)
      end

      it 'logs errors and continues on failure' do
        allow_any_instance_of(InsightsPrivilegeMigration).to receive(:insights_migration_required?).and_return(true)
        allow_any_instance_of(RoleUpdateService).to receive(:call).and_raise('save failed')
        supervisor_role = Account.current.roles.where(name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME)
        allow_any_instance_of(Account).to receive(:roles).and_return(supervisor_role)
        expect(Rails.logger).to receive(:error).with(/Error while adding insights privilege/)
        InsightsPrivilegeMigration.new.call
      end

      it 'continue other role migration even in role update failure' do
        custom_role = double('Role', name: 'My Custom Role', save: false, abilities: [], privilege_list: nil)
        allow_any_instance_of(InsightsPrivilegeMigration).to receive(:agent_roles).and_return(
          double(find_each: nil).tap { |d| allow(d).to receive(:find_each).and_yield(custom_role) }
        )
        allow(custom_role).to receive(:privilege_list=)
        allow_any_instance_of(InsightsPrivilegeMigration).to receive(:insights_migration_required?).and_return(true)
        allow_any_instance_of(InsightsPrivilegeMigration).to receive(:insights_privilege_required?).and_return(true)
        allow_any_instance_of(RoleUpdateService).to receive(:call).and_return(false)
        insights_migration = InsightsPrivilegeMigration.new
        insights_migration.call
        expect(insights_migration.instance_variable_get(:@migrated_roles)).to eq([])
      end
    end
  end
end
