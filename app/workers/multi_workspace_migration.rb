# frozen_string_literal: true
class MultiWorkspaceMigration < BaseWorker
  sidekiq_options queue: :workspace
  ADMIN_MODULES = %w(default_slas default_olas default_business_calendar)

  MULTIPLE_ASSOCIATED_MODULE = %w(default_olas default_slas)
  SINGLE_ASSOCIATED_MODULE = %w(default_business_calendar)

  def perform(args)
    Account.current.global_workspace_from_cache.make_current
    args.symbolize_keys!
    migrate_admin_modules
    migrate_task_business_rules if Account.current.itsm_task_business_rule?
    InstanceManagement::ConfigSet.empty_config_sets_by_ws(Workspace.primary_workspace_display_id)
  end

  private

  def migrate_admin_modules
    ADMIN_MODULES.each do |admin_module|
      begin
        admin_objs = Account.current.safe_send(admin_module)
        next if admin_objs.blank?
        migrate_to_global_workspace(admin_objs, admin_module)
      rescue => e
        Rails.logger.info "Exception in single workspace migration while migrating #{admin_module}  #{e.message}"
        NewRelic::Agent.notice_error(e)
      end
    end
  end

  def migrate_to_global_workspace(obj_array, admin_module)
    migrate_obj(obj_array) if SINGLE_ASSOCIATED_MODULE.include?(admin_module)
    migrate_all_objs(obj_array) if MULTIPLE_ASSOCIATED_MODULE.include?(admin_module)
  end

  def migrate_obj(obj)
    begin
      obj.remove_configuration if obj.respond_to?(:remove_configuration)
      obj.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      obj.save!
    rescue => e
      Rails.logger.info "Exception while migrating primary to global #{obj.inspect} #{e.message}"
      NewRelic::Agent.notice_error(e)
    end
  end

  def migrate_all_objs(obj_array)
    obj_array.each do |obj|
      migrate_obj(obj)
    end
  end

  def migrate_task_business_rules
    task_br_modules = [ItilBusinessRule::Constants::MODULE_TYPE[:ticket_task], ItilBusinessRule::Constants::MODULE_TYPE[:change_task], ItilBusinessRule::Constants::MODULE_TYPE[:problem_task]]
    migrate_all_objs(Account.current.business_rules.where(module_type: task_br_modules))
  end
end
