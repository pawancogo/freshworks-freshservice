# frozen_string_literal: true
class SingleWorkspaceMigration < BaseWorker
  sidekiq_options queue: :delete_workspace
  # Move sla / bh / CSAT / BR / supervisor rules from global to primary workspace on single_workspace mode
  ADMIN_MODULES = { 'ws_sla_policies': 'ASC',
                    'ws_business_calendars': 'ASC',
                    'ws_surveys': 'ASC',
                    'ws_business_rules': 'DESC',
                    'ws_supervisor_rules': 'DESC'
  }

  def perform(args)
    args.symbolize_keys!
    Sharding.select_shard_of(args[:current_account_id]) do
      account = Account.fetch_by_id(args[:current_account_id]).make_current
      ActsAsTenant.current_tenant = account
      @global_workspace = account.global_workspace_from_cache
      @primary_workspace = account.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id].make_current
      # Move credential from global to primary workspace on single_workspace mode
      migrate_to_primary_workspace(@global_workspace.itil_credentials, false)
      migrate_global_and_primary_modules
      # Move workflows from global to primary workspace on single_workspace mode
      migrate_workflows
      migrate_csat_survey_data
      migrate_to_primary_workspace(@global_workspace.ws_business_objects) # Migrate global ws business objects
      remove_workspace_from_asset_association_field_personalisations

      InstanceManagement::ConfigSet.empty_config_sets_by_ws(Workspace.primary_workspace_display_id)
      InstanceManagement::ConfigSet.empty_config_sets_by_ws(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      InstanceManagement::ConfigSet.move_config_sets_from_gs_to_ws(Workspace.primary_workspace_display_id)
    end
  end

  def migrate_agents_to_primary_workspace
    # fetch all the agents, those not belongs to primary workspace
    primary_workspace_display_id = Workspace.primary_workspace&.display_id
    non_primary_workspace_agents = @account.all_agents_except_specific_workspace_belonging(primary_workspace_display_id)
    non_primary_workspace_agents.each do |agent|
      agent.user.workspace_privileges.new({ user_id: agent.user.id, workspace_id: primary_workspace_display_id }).save
    end
  end

  def migrate_global_and_primary_modules
    ADMIN_MODULES.map do |admin_module, position_type|
      begin
        admin_objs = @global_workspace.safe_send(admin_module)
        next if admin_objs.blank?
        migrate_to_primary_workspace(admin_objs, true, get_position_count(position_type, admin_module))
      rescue => e
        Rails.logger.info "Exception in single workspace migration while migrating #{admin_module}  #{e.message}"
        NewRelic::Agent.notice_error(e)
      end
    end
  end

  def migrate_workflows
    Workflow::WF_MODULES_LIST.map do |_module_name, module_id|
      begin
        workflows = @global_workspace.safe_send('ws_all_workflows').where({ module_id: module_id })
        next if workflows.blank?
        migrate_to_primary_workspace(workflows, true, get_workflows_position_count(module_id))
        workflows.each { |workflow| migrate_to_primary_workspace(workflow.events, false) }
      rescue => e
        Rails.logger.info "Exception in migrate#{_module_name}_workflows to global #{e.message}"
        NewRelic::Agent.notice_error(e)
      end
    end
  end

  def get_position_count(position_type, admin_module)
    increment_flow = position_type.eql?('ASC')
    count = (increment_flow ? @primary_workspace : @global_workspace).safe_send(admin_module).map(&:position).reject(&:blank?).max() || 0
    return count + 1 if increment_flow
    # This count is calculated if primary workspace already has negative position we need to add position accordingly during global to primary migration
    primary_ws_min_pos = @primary_workspace.safe_send(admin_module).map(&:position).reject(&:blank?).min() || 0
    ((primary_ws_min_pos < 0) ? (-count + primary_ws_min_pos) : (-count + 1))
  end

  def get_workflows_position_count(module_id)
    count = @global_workspace.safe_send('ws_all_workflows').where({ module_id: module_id }).map(&:position).reject(&:blank?).max() || 0
    # This count is calculated if primary workspace already has negative position we need to add position accordingly during global to primary migration
    primary_ws_min_pos = @primary_workspace.safe_send('ws_all_workflows').where({ module_id: module_id }).map(&:position).reject(&:blank?).min() || 0
    ((primary_ws_min_pos < 0) ? (-count + primary_ws_min_pos) : (-count + 1))
  end

  def migrate_to_primary_workspace(obj_array, set_position = false, count = 1)
    obj_array.each do |obj|
      begin
        obj.remove_configuration if obj.respond_to?(:remove_configuration)
        if set_position
          obj.position = count
          count = count + 1
        end
        obj.workspace_id = @primary_workspace.display_id
        obj.save!
      rescue => e
        Rails.logger.info "Exception while migrating primary to global #{obj.inspect} #{e.message}"
        NewRelic::Agent.notice_error(e)
      end
    end
  end

  def remove_workspace_from_asset_association_field_personalisations
    begin
      Cmdb::AssetAssociationConfigFields.remove_workspace_field_from_personalisations
    rescue => e
      Rails.logger.info "Exception while removing workspace field from asset_association field personalisations #{e.message} - #{e.backtrace[0..2].join("\n")}"
    end
  end

  def migrate_csat_survey_data
    return unless Account.current.csat_survey_serv?
    migrate_csat_survey_trigger
    migrate_csat_survey
  end

  def migrate_csat_survey
    begin
      @global_workspace.make_current
      survey_list = ::Csat::SurveyBulkService.call(action: :list, params: { state: ::Csat::Constants::STATUS_ACTIVE_PAUSE_DRAFT_SURVEYS, per_page: ::Csat::Constants::SURVEY_BATCH_SIZE })
      return unless survey_list.is_a?(Hash) && survey_list['surveys'].present?

      bulk_response = ::Csat::SurveyBulkService.call(action: :bulk_patch_update, params: { request_body: construct_survey_request_body(survey_list) })
      Rails.logger.info "Successfully migrated csat_surveys - account_id : #{Account.current.id}" if bulk_response.blank? # Api return empty when success.
    rescue => e
      Rails.logger.info "Exception while migrating csat survey primary to global #{e.message}"
    ensure
      Workspace.reset_current
      @primary_workspace.make_current
    end
  end

  def construct_survey_request_body(survey_list)
    primary_ws_display_id = @primary_workspace.display_id.to_s
    {
      'surveys' => survey_list['surveys'].map { |survey| survey['id'] }.map do |survey_id|
        {
          'survey_id' => survey_id,
          'fields_to_update' => {
            'workspace_id' => primary_ws_display_id
          }
        }
      end
    }
  end

  def migrate_csat_survey_trigger
    migrate_to_primary_workspace(@global_workspace.safe_send('survey_triggers').transactional.active, true, get_position_count('ASC', 'survey_triggers'))
    migrate_to_primary_workspace(@global_workspace.safe_send('survey_triggers').inactive)
    migrate_to_primary_workspace(@global_workspace.safe_send('survey_triggers').scheduled)
  end
end
