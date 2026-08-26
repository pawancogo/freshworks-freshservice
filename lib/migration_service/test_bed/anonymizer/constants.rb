# frozen_string_literal: true
module MigrationService
  module TestBed
    module Anonymizer
      module Constants
        ANONYMISATION_DETAILS = {
          'AccountAdditionalConfiguration' => {

          },
          'UserFieldGroupConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'UserFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text},
              {column_name: :label_in_portal, data_type: :text}
            ]
          },
          'DepartmentFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'PurchaseOrderFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'VendorFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'SoftwareFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'RelationshipTypeConfiguration' => {

          },
          'VendorConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'AssetDepreciationConfiguration' => {

          },
          'AssetTypeConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'AssetTypeFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'ProductConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'RoleConfiguration' => {

          },
          'LocationConfiguration' => {

          },
          'DepartmentConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'UserConfiguration' => {
            custom_class: :user
          },
          'AgentConfiguration' => {
            custom_class: :agent
          },
          'RequesterGroupConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'CabConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'WorkspaceConfiguration' => {

          },
          'BusinessCalendarConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'WorkScheduleConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'AgentGroupConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'WorkspacePermissionConfiguration' => {

          },
          'TicketClosureRulesConfiguration' => {

          },
          'ProblemClosureRulesConfiguration' => {

          },
          'ItilCredentialConfiguration' => {
            custom_class: :credentials
          },
          'TicketFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text},
              {column_name: :label_in_portal, data_type: :text}
            ]
          },
          'ChangeFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'ChangeAnalysisFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'ReleaseFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'ProblemFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'TicketTaskFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'ProblemTaskFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'ChangeTaskFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'ReleaseTaskFieldConfiguration' => {
            columns: [
              {column_name: :label, data_type: :text}
            ]
          },
          'AssetConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'DocumentTemplateConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'ServiceCatalogSharedFieldConfiguration' => {

          },
          'CatalogCategoryConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'CatalogItemConfiguration' => {
            custom_class: :catalog_item
          },
          'TicketBusinessCalendarPolicyConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'ChangeBusinessCalendarPolicyConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'ProblemBusinessCalendarPolicyConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'BusinessObjectConfiguration' => {
            custom_class: :business_object
          },
          'TicketSlaPolicyConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'ChangeSlaPolicyConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'ProblemSlaPolicyConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'TicketOlaPolicyConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'ChangeOlaPolicyConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'ProblemOlaPolicyConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'ReleaseOlaPolicyConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'TicketBusinessRuleConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'ChangeBusinessRuleConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'ServiceRequestBusinessRuleConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'StateFlowConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          },
          'TicketEventWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'TicketScheduleWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'ChangeEventWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'ChangeScheduleWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'ProblemEventWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'ProblemScheduleWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'ReleaseEventWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'ReleaseScheduleWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'AssetEventWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'AssetScheduleWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'IttaskEventWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'IttaskScheduleWorkflowConfiguration' => {
            custom_class: :workflow
          },
          'SupervisorRuleConfiguration' => {
            columns: [
              {column_name: :name, data_type: :text}
            ]
          }
        }
      end
    end
  end
end
