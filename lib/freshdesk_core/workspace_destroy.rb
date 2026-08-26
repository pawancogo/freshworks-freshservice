# frozen_string_literal: true
module FreshdeskCore::WorkspaceDestroy
  BATCH_SIZE = 100
  REC_DELETION_CUTOFF = 1000

  TPCR_MODELS = %w(Helpdesk::Ticket
    Itil::Change
    Itil::Problem
    Itil::Release
    Itil::ItTask
  )

  ASSET_MODELS = %w(Cmdb::ConfigItem
    Cmdb::Contract
    Cmdb::Application
    Pom::PurchaseOrder
  )

  SOLUTION_MODELS = %w(Solution::Article
    Solution::Folder
    Solution::Category
  )

  TRANSACTIONAL_MODELS = TPCR_MODELS + ASSET_MODELS + SOLUTION_MODELS + %w( Itil::Announcement )

  # Do not change the model order
  ADMIN_CONFIG_WS_MODELS = %w(Helpdesk::SlaPolicy
    Helpdesk::OlaPolicy
    Workflow::WfBase
    Itil::BusinessObject
    Itil::Schedule
    BusinessCalendar
    ScenarioAutomation
    PriorityMatrix
    BusinessRule
    Itil::FormTemplate
    Helpdesk::TagUse
    VaRule
    StateMachine::StateFlow
    Admin::CannedResponses::Response
    Admin::CannedResponses::Folder
    Itil::EmailNotification
    Itil::Credentials
    EmailConfig
    Admin::DkimConfig
    Catalog::Item
    Catalog::Category
    Helpdesk::TicketField
    Itil::CustomFormField
    Itil::ProblemField
    Itil::ChangeField
    Itil::ReleaseField
    Itil::ChangeAnalysisField
    FlexifieldDefEntry
    ::Config
    Survey
    ApprovalModuleMapping
    AgentGroup
    Group
    UserRole
    WorkspacePrivilege
    Itil::ChangeWindow
    Quest
    ScoreboardLevel
    ScoreboardRating
    SupportScore
    DocumentTemplate
    Helpdesk::FieldChoiceWsMapping
    Csat::SurveyTrigger
    Catalog::RequestedDocument
    Policy::Ticket::XlaPolicy
    Policy::Change::RiskPolicy
    XlaDetail
  )

  WS_MODELS_TO_DESTROY = TRANSACTIONAL_MODELS + ADMIN_CONFIG_WS_MODELS

  def destroy_workspace
    return if Account.current.blank? || Workspace.current.blank?
    RequestStore.store[:skip_inst_config_action] = true
    remove_ws_ams_data
    remove_ws_waas_data
    remove_ws_ocs_data
    purge_ws_post_incident_reports
    delete_workspace_config_sets
    delete_workspace_models
    delete_ca_folders_from_table
    purge_ws_communications_s3_data
    delete_all_exclusive_associations
  ensure
    RequestStore.delete(:skip_inst_config_action)
  end

  def delete_workspace_models
    WS_MODELS_TO_DESTROY.concat(WorkspaceStrategies::Helpers::Workspace.fetch(:additional_deletable_models))
    WS_MODELS_TO_DESTROY.each do |model|
      next if model.eql?('EmailConfig') && Workspace.current.default_workspace?
      model_class = ActiveRecord::Base.const_get(model)
      # To be removed when all workspace_id column is available in all models in WS_MODELS_TO_DESTROY
      next unless model_class.column_names.include?('workspace_id')
      model_class = model_class.where({account_id: Account.current.id, workspace_id: Workspace.current.display_id})
      del_rec_cnt = 0
      model_class.find_in_batches(batch_size: BATCH_SIZE) do |rec|
        rec.each(&:destroy)
        del_rec_cnt += BATCH_SIZE
        if del_rec_cnt == REC_DELETION_CUTOFF
          sleep(2)
          del_rec_cnt = 0
        end
      end
    end
  end

  def delete_all_exclusive_associations
    Workspace.current.associated_users.find_each(batch_size: BATCH_SIZE) do |record|
      record.workspace_users.where(workspace_id: Workspace.current.display_id).destroy_all

      record.destroy unless record.member_workspaces.where.not(display_id: Workspace.current.display_id).exists?
    end
  end

  def delete_workspace_config_sets
    Workspace.current.config_sets.select(:id).find_in_batches(batch_size: BATCH_SIZE) do |batch|
      css = batch.map(&:id)
      begin
        InstanceManagement::ConfigSetItem.where(config_set_id: css).select(:id).find_in_batches(batch_size: BATCH_SIZE) do |batch|
          csis = batch.map(&:id)
          InstanceManagement::Utils.retry_on_deadlock_timeout do
            InstanceManagement::ConfigSetItem.where(id: csis).delete_all
          end
        end

        InstanceManagement::Utils.retry_on_deadlock_timeout do
          InstanceManagement::ConfigSet.where(id: css).delete_all
        end
      rescue => e
        message = "message = #{e.message} | config_set_ids = #{css}"
        ::Utils::TaggedLogger.info(message, self.class.name, 'RemoveConfig', 'Exception', 'ConfigSetDelete', nrel: 1)
        ::Utils::TaggedLogger.info(e.backtrace, self.class.name, 'RemoveConfig', 'Exception', 'ConfigSetDelete')
      end
    end
  end

  def remove_ws_ams_data
    Ams::WorkspaceWorker.enqueue({ action: 'delete', account_id: Account.current.id, workspace_id: Workspace.current.try(:display_id) }) if ::Config.alert_management(Workspace.current)
  end

  def remove_ws_ocs_data
    Ocs::Worker::WorkspaceDeleter.enqueue(Workspace.current.try(:display_id))
  end

  def remove_ws_waas_data
    WorkflowService::WorkspaceDeleter.enqueue(account_id: Account.current.id, workspace_id: Workspace.current.try(:display_id))
  end

  def delete_ca_folders_from_table # confirm_destroy(app/models/admin/canned_responses/folder.rb) - will rollback the transaction if default folder is destroyed.
    delete_query = "DELETE FROM ca_folders WHERE account_id = #{Account.current.id} AND workspace_id = #{Workspace.current.try(:display_id)}"
    ActiveRecord::Base.connection.execute(delete_query)
  end

  def purge_ws_communications_s3_data
    return if Workspace.current.communications.blank?

    Communication::DeleteWsCommunicationsWorker.enqueue({ workspace_id: Workspace.current.display_id })
    end

  def purge_ws_post_incident_reports
    return if Workspace.current.post_incident_reports.blank?

    Ticket::PostIncidentReport::DeleteWsWorker.enqueue({ workspace_id: Workspace.current.display_id })
  end
end
