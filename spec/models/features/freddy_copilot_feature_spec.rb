# frozen_string_literal: true
require 'spec_helper'

describe FreddyCopilotFeature do
  include RolesHelper

  let(:central_similar_incident_feature_name) do
    Freddy::CopilotConstants::CENTRAL_FEATURE_MAPPING[:similar_incident_suggester]
  end

  context 'feature create' do
    before(:each) do
      @account.features.freddy_copilot.destroy if @account.features_included?(:freddy_copilot)
      @account.roles.find_by(default: true, name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME)&.destroy!
      @account.clear_account_features_cache
      @account.reload
    end

    it 'Should create copilot roles post feature create' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      expect(@account.roles.where(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME)).to be_empty
      @account.features.freddy_copilot.create
      expect(@account.reload.roles.where(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME).count).to eq(1)
    end

    it 'Should create insight role only for non ESM  post feature create' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      @account.roles.find_by(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)&.destroy!
      allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
      expect(@account.roles.where(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)).to be_empty
      @account.features.freddy_copilot.create
      expect(@account.reload.roles.where(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)).to be_empty
    end

    it 'Should skip create copilot roles post feature create when role already present' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      user_role = Helpdesk::Roles::CO_PILOT_ROLE
      Role.seed(:account_id, :name) do |role|
        role.account_id = Account.current.id
        role.name = user_role[0]
        role.default = true
        role.privilege_list = user_role[1]
        role.description = user_role[2]
        role.modules_scope = Role.get_scopes(user_role[1])
        role.role_type = user_role[4]
      end
      expect(@account.roles.where(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME).count).to eq(1)
      @account.features.freddy_copilot.create
      expect(@account.roles.where(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME).count).to eq(1)
    end
    context 'central similar incident (STS geo) dispatch' do
      it 'enqueues FreshPipe with similar incident feature payload when ai_copilot_sts_geo_slider? is enabled' do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(false)
        freshpipe_jobs = []
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue) do |worker, args|
          freshpipe_jobs << [worker, args] if worker == FreshPipe
        end
        @account.features.freddy_copilot.create
        matching = freshpipe_jobs.any? do |_w, a|
          props = a.dig(:params, :payload, :model_properties) || a.dig(:params, :payload, 'model_properties')
          next false unless props
          (props[:name] || props['name']) == central_similar_incident_feature_name
        end
        expect(matching).to be(true)
      end

      it 'does not enqueue similar incident central payload when ai_copilot_sts_geo_slider? is disabled' do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(false)
        allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(false)
        freshpipe_jobs = []
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue) do |worker, args|
          freshpipe_jobs << [worker, args] if worker == FreshPipe
        end
        @account.features.freddy_copilot.create
        matching = freshpipe_jobs.any? do |_w, a|
          props = a.dig(:params, :payload, :model_properties) || a.dig(:params, :payload, 'model_properties')
          next false unless props
          (props[:name] || props['name']) == central_similar_incident_feature_name
        end
        expect(matching).to be(false)
      end
    end

    it 'Should skip create insight role for esm' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return(nil)
      allow(BaseRedis).to receive(:get_key).with(@account.copilot_license_key).and_return(0)
      allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      user_role = Helpdesk::Roles::INSIGHTS_ROLE
      Role.seed(:account_id, :name) do |role|
        role.account_id = Account.current.id
        role.name = user_role[0]
        role.default = true
        role.privilege_list = user_role[1]
        role.description = user_role[2]
        role.modules_scope = Role.get_scopes(user_role[1])
        role.role_type = user_role[4]
      end
      insight_role = @account.reload.roles.find_by(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)
      @account.features.freddy_copilot.create
      account_manager = @account.reload.account_managers.order(:id).first
      expect(account_manager.user_roles.where(role_id: insight_role.id).count).to eq(0)
    end

    it 'Should add create insight role for itsm' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(Account).to receive(:esm_cloud_type?).and_return(false)
      allow(BaseRedis).to receive(:get_key).and_return(nil)
      allow(BaseRedis).to receive(:get_key)
                            .with(Account.current.copilot_license_key)
                            .and_return('-1')  # or any negative string
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      user_role = Helpdesk::Roles::INSIGHTS_ROLE
      Role.seed(:account_id, :name) do |role|
        role.account_id = Account.current.id
        role.name = user_role[0]
        role.default = true
        role.privilege_list = user_role[1]
        role.description = user_role[2]
        role.modules_scope = Role.get_scopes(user_role[1])
        role.role_type = user_role[4]
      end
      insight_role = @account.reload.roles.find_by(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)
      @account.features.freddy_copilot.create
      account_manager = @account.reload.account_managers.order(:id).first
      expect(account_manager.user_roles.where(role_id: insight_role.id).count).to eq(1)
    end

    it 'Should create copilot roles post feature create for sandbox account' do
      allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      expect(@account.roles.where(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME)).to be_empty
      @account.features.freddy_copilot.create
      expect(@account.reload.roles.where(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME).count).to eq(1)
    end

    it 'calls CopilotFeatureDispatcher.handle_addon_feature_create after feature create' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      expect(Freddy::Central::CopilotFeatureDispatcher).to receive(:handle_addon_feature_create)
      @account.features.freddy_copilot.create
    end

    it 'does not call sync_tfs_fields on feature create (handled by activate_tfs_fields on first toggle)' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      helper = instance_double(Freddy::Central::TicketFieldSuggesterHelper)
      allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(helper)
      allow(helper).to receive(:sync_tfs_fields)
      @account.features.freddy_copilot.create
      expect(helper).not_to have_received(:sync_tfs_fields)
    end
  end

  context 'feature destroy' do
    before(:each) do
      @account.features.freddy_copilot.create unless @account.features_included?(:freddy_copilot)
      @account.clear_account_features_cache
      @account.reload
    end

    it 'enqueues similar incident feature_destroy when ai_copilot_sts_geo_slider? is enabled' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(false)
      freshpipe_jobs = []
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue) do |worker, args|
        freshpipe_jobs << [worker, args] if worker == FreshPipe
      end
      @account.features.freddy_copilot.destroy
      matching = freshpipe_jobs.any? do |_w, a|
        next false unless a.dig(:params, :payload_type) == 'feature_destroy'
        props = a.dig(:params, :payload, :model_properties) || a.dig(:params, :payload, 'model_properties')
        next false unless props
        (props[:name] || props['name']) == central_similar_incident_feature_name
      end
      expect(matching).to be(true)
    end

    it 'enqueues similar incident feature_destroy when freddy_copilot_addon? is already false (downgrade)' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
      allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(false)
      freshpipe_jobs = []
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue) do |worker, args|
        freshpipe_jobs << [worker, args] if worker == FreshPipe
      end
      @account.features.freddy_copilot.destroy
      matching = freshpipe_jobs.any? do |_w, a|
        next false unless a.dig(:params, :payload_type) == 'feature_destroy'
        props = a.dig(:params, :payload, :model_properties) || a.dig(:params, :payload, 'model_properties')
        next false unless props
        (props[:name] || props['name']) == central_similar_incident_feature_name
      end
      expect(matching).to be(true)
    end

    it 'Should destroy copilot roles post feature destroy' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      expect(@account.roles.where(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME).count).to eq(1)
      @account.features.freddy_copilot.destroy
      expect(@account.reload.roles.where(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME).count).to eq(0)
    end

    it 'calls CopilotFeatureDispatcher.handle_addon_feature_destroy on feature destroy' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      expect(Freddy::Central::CopilotFeatureDispatcher).to receive(:handle_addon_feature_destroy)
      @account.features.freddy_copilot.destroy
    end

    it '#tfs_fields_destroy enqueues TfsFieldsDestroyWorker when tfs_unification? is true' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(true)

      sidekiq_calls = []
      allow(SidekiqWorker).to receive(:enqueue) { |klass, params| sidekiq_calls << [klass, params] }

      @account.features.freddy_copilot.destroy

      tfs_jobs = sidekiq_calls.select { |k, _| k == Freddy::TfsFieldsDestroyWorker }
      expect(tfs_jobs.size).to eq(1)
      expect(tfs_jobs.first.last).to eq({ account_id: @account.id })
    end

    it '#tfs_fields_destroy returns early when tfs_unification? is false' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow(@account).to receive(:tfs_unification?).and_return(false)
      expect(Config).not_to receive(:destroy_ml_tfs!)
      expect(Freddy::Central::TicketFieldSuggesterHelper).not_to receive(:new)
      @account.features.freddy_copilot.destroy
    end

    it 'Should not destroy copilot role if it does not exist' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(FreddyCopilotFeature).to receive(:copilot_role).and_return(nil)
      @account.features.freddy_copilot.destroy
      expect(@account.reload.roles.where(name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME).count).to eq(1)
    end

    it 'Should destroy copilot roles & legacy roles in all custom roles post feature destroy when legacy feature not present' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      create_role({ name: "test co pilot only #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::CO_PILOT_ONLY_PRIVILEGES})
      create_role({ name: "test co pilot with legacy #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::FREDDY_AI_PRIVILEGES})
      expect(@account.roles.select { |role| role.abilities.include?(:freddy_co_pilot) }.count).to eq(3)
      @account.features.freddy_copilot.destroy
      expect(@account.reload.roles.select { |role| role.abilities.include?(:freddy_co_pilot) }.count).to eq(0)
    end

    it 'Should destroy copilot roles only in all custom roles post feature destroy when legacy feature present' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      create_role({ name: "test co pilot only #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::CO_PILOT_ONLY_PRIVILEGES})
      create_role({ name: "test co pilot with legacy #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::FREDDY_AI_PRIVILEGES})
      create_role({ name: "test co pilot legacy #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::FREDDY_MIGRATION_PRIVILEGES})
      expect(@account.roles.select { |role| role.abilities.include?(:freddy_co_pilot) }.count).to eq(3)
      @account.features.freddy_copilot.destroy
      expect(@account.reload.roles.select { |role| role.abilities.include?(:freddy_co_pilot) }.count).to eq(0)
      expect(@account.reload.roles.select { |role| role.abilities.include?(:ticket_field_suggester) }.count).to eq(1)
    end

    it 'Should destroy copilot roles only in all custom & default roles post feature destroy when legacy feature present for sandbox account' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      # allow_any_instance_of(Account).to receive(:has_sandbox?).and_return(true)
      create_role({ name: "test co pilot only #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::CO_PILOT_ONLY_PRIVILEGES})
      create_role({ name: "test co pilot with legacy #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::FREDDY_AI_PRIVILEGES})
      create_role({ name: "test co pilot legacy #{(Time.now.to_f * 1000).to_i}", privilege_list: Helpdesk::Roles::FREDDY_MIGRATION_PRIVILEGES})
      expect(@account.roles.select { |role| role.abilities.include?(:freddy_co_pilot) }.count).to eq(3)
      @account.features.freddy_copilot.destroy
      expect(@account.reload.roles.select { |role| role.abilities.include?(:freddy_co_pilot) }.count).to eq(0)
      expect(@account.reload.roles.select { |role| role.abilities.include?(:ticket_field_suggester) }.count).to eq(1)
    end
    context 'assigning insight role' do
      it 'does not add insight role for ESM account' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        allow(BaseRedis).to receive(:get_key)
                              .with(@account.copilot_license_key)
                              .and_return('-1') # triggers assign_freddy_role

        feature = @account.features.freddy_copilot
        feature.send(:assign_freddy_role)

        insight_role_id = @account.roles.find_by(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME).id
        account_manager = @account.account_managers.order(:id).first
        expect(account_manager.user_roles.where(role_id: insight_role_id).count).to eq(0)
      end

      it 'adds insight role for non-ESM account' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(false)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        allow(BaseRedis).to receive(:get_key)
                              .with(@account.copilot_license_key)
                              .and_return('-1') # triggers assign_freddy_role

        feature = @account.features.freddy_copilot
        feature.send(:assign_freddy_role)

        insight_role_id = @account.roles.find_by(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME).id
        account_manager = @account.account_managers.order(:id).first
        expect(account_manager.user_roles.where(role_id: insight_role_id).count).to eq(1)
      end
    end
  end
end



