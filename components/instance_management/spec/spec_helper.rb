# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
require 'factory_bot_rails'
require_relative './lib/instance_management/modules/shared_examples/configuration_actions'
require Rails.root.join('spec/support/account_helper.rb')

RSpec.configure do |config|
  config.include AccountHelper
  config.include GroupHelper

  config.before(:all, instance_management: true) do
    @routes = InstanceManagement::Engine.routes
    InstanceManagement::ClonedInstance.destroy_all
    @klass = MigrationService::Steps::OrganizeWs::ApiNamePopulator
    @klass.update_migration_status(@account, 'completed')
    @account.cloned_instances.destroy_all
    @account.features.instance_management.create
    newrelic_begin_rescue do
      ActiveRecord::Base.connection.execute("insert into features(type, account_id) values ('InstanceManagementEnableFeature' , #{@account.id})")
    end
    key = MemcacheKeys.key(:features_list, @account.id)
    ::MemcacheKeys.delete_from_cache key
    @account.reset_feature_from_cache_variable
    setup_feature(@account)
    RSpec::Mocks.with_temporary_scope do
      allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(EmailConfig.first) # primary email config not populating
      $redis_others.flushall
      @source_account = Account.find_by(name: 'Source account') || create_new_esm_account('Source account'.dup, 'source-test'.dup)
      setup_feature(@source_account.make_current)
      @source_account.global_workspace_from_cache.make_current
      create_purchase_order_form(@source_account)
      create_group(@source_account)
      $redis_others.flushall
      @target_account = Account.find_by(name: 'Target account') || create_new_esm_account('Target account'.dup, 'target-test'.dup)
      $redis_others.flushall
      @cloned_account = Account.find_by(name: 'Cloned account') || create_new_esm_account('Cloned account'.dup, 'clone-test'.dup)
      setup_feature(@target_account.make_current)
      @target_account.global_workspace_from_cache.make_current
      create_purchase_order_form(@target_account)
      create_group(@target_account)
      @source_account.make_current
      ActsAsTenant.current_tenant = @source_account
      @klass.update_migration_status(@source_account, 'completed')
      @klass.update_migration_status(@target_account, 'completed')
      @source_cloned_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: @source_account.id)
      @target_cloned_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: @target_account.id)
      @source_cloned_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: @source_account.id)
      @target_cloned_instance ||= FactoryBot.create(:cloned_instance, {cloned_account_id: @target_account.id, clone_type: 2, parent_account_id: @source_account.id, source_account_id: @source_account.id, status: :completed})
      @source_cloned_instance ||= FactoryBot.create(:cloned_instance, {cloned_account_id: @source_account.id, clone_type: 2, parent_account_id: @source_account.id, source_account_id: @source_account.id, status: :completed})
    end
  end

  config.after(:all, instance_management: true) do
    @routes = Rails.application.routes
    @account.features.instance_management.destroy
    @account.features.instance_management_enable.destroy
    @account.reset_feature_from_cache_variable
    @account.make_current
    ActsAsTenant.current_tenant = @account
    InstanceManagement::ClonedInstance.destroy_all
   end

  config.include FactoryBot::Syntax::Methods

  private

  def setup_feature(account_rec)
    return unless account_rec
    account_rec.features.instance_management.create
    account_rec.clear_system_user_from_cache
    InstanceManagement::ClonedInstance.create_default_instance
    account_rec.reset_feature_from_cache_variable
  end

  def create_purchase_order_form(account)
    po_form = account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
    po_form.save!
  end
end
