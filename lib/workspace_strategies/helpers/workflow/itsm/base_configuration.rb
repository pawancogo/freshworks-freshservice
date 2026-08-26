# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Workflow
      module Itsm
        module BaseConfiguration
          extend Va::WorkflowStrategyHelperMethods
          extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
          extend self

          private

          def allowed_keys
            @allowed_keys ||= %i(workspace_data lookup_init_data department_event_options job_title_filter_options location_filter_options
              requester_group_filter_options department_filter_options entity_meta_data workspace_info agent_group workspace_filters
              send_email_to_choices sharer_choices lookup_restriction? application_user reply_emails department_list catalog_items approval_options
              job_titles locations requester_group_choices itil_placeholders? source_type_list fetch_from_email set_requester_config set_request_for_config stage_change_event_config translate_requester_text user_belongs_to_scope?
              catalog_items_filter can_populate_value? catalog_categories_filter all_catalog_items
            ).freeze
          end

          def itsm_can_populate_value?
            @can_populate_value = !::Workspace.current.global_workspace?
          end

          def itsm_workspace_data
            false
          end

          def itsm_lookup_init_data(lf_field:, module_name:, wf_values:, any:)
            lookup_values = fetch_lookup_values(lf_field, module_name, wf_values)
            wf_values.each { |val| lookup_values.push(any) if val == Va::WfAutomationDefinition::BLANK_VALUE }
            lookup_values.map { |val| { id: val[0], name: val[1] } } || []
          end

          def itsm_department_event_options(department_list_choices:, any:, none:)
            label = Account.current.features_included?(:msp_plugin) ? I18n.t('observer_events.company_is_updated') : I18n.t('observer_events.department_is_updated')
            [:department_id_value, label, :dropdown, [any, none].concat(department_list_choices), 2]
          end

          def itsm_job_title_filter_options(job_title_choices)
            { domtype: :multiple_select, operatortype: :text_with_list, choices: job_title_choices }
          end

          def itsm_location_filter_options(location_choices)
            { domtype: :dropdown_with_cls, operatortype: :multi_select_belongs_to, choices: location_choices }
          end

          def itsm_requester_group_filter_options(requester_groups_choices)
            { domtype: :dropdown, operatortype: :multi_dropdown, choices: requester_groups_choices }
          end

          def itsm_department_filter_options(department_list_choices)
            { name: :department_name, value: (::Account.current.msp_enabled? ? I18n.t('company_name') : I18n.t('department_name')), operatortype: :multi_select_text }.merge(dep_hash(department_list: department_list_choices))
          end

          def itsm_entity_meta_data(agent_records:); end

          def itsm_workspace_info
            @itsm_workspace_info ||= { name: 'workspace_id', label: 'Workspace', field_type: 'default_workspace', default: false, required: false, date_only: false }
          end

          def itsm_agent_group(node)
            populate_node_choice(node)
          end

          def itsm_workspace_filters(filter_hash:, options:); end

          def itsm_send_email_to_choices
            [
              [Va::Action::DEPARTMENT_HEAD, ::Account.current.msp_enabled? ? I18n.t("itil.departments.department_head_msp") : I18n.t("itil.departments.department_head")],
              [Va::Action::REPORTING_MANAGER, I18n.t("user.reporting_manager")],
              [Va::Action::TKT_CC_USERS, I18n.t("admin.workflow.tkt_cc_users")],
              [Va::Action::REPLY_CC_USERS, I18n.t("admin.workflow.reply_cc_users")],
              [Va::Action::ALL_CC_USERS, I18n.t("admin.workflow.all_cc_users")],
              [Va::Action::EVENT_PERFORMER, I18n.t("admin.workflow.event_performer")],
              [Va::Action::REQUESTER, I18n.t("admin.workflow.dialog.requested_for")]
            ]
          end

          def itsm_sharer_choices
            [
              [Va::Action::DEPARTMENT_HEAD, ::Account.current.msp_enabled? ? I18n.t("itil.departments.department_head_msp") : I18n.t("itil.departments.department_head")],
              [Va::Action::REPORTING_MANAGER, I18n.t("user.reporting_manager")],
              [Va::Action::REPLY_CC_USERS, I18n.t("admin.workflow.reply_cc_users")],
              [Va::Action::ALL_CC_USERS, I18n.t("admin.workflow.all_cc_users")],
              [Va::Action::EVENT_PERFORMER, I18n.t("admin.workflow.event_performer")],
              ([Va::Action::IMPACTED_SERVICES_OWNERS, I18n.t('js_translations.workflows.owners_of_impacted_services')] if Account.current.itil_enabled? && !Account.current.itam_powered_from_device42?),
              [Va::Action::ASSIGNEE_OF_TASKS, I18n.t('js_translations.workflows.assignee_of_tasks')],
              [Va::Action::APPROVERS, I18n.t('js_translations.workflows.approvers')],
              [Va::Action::REQUESTED_FOR, I18n.t('admin.workflow.placeholders.requested_for')]
            ].compact
          end

          def itsm_lookup_restriction?(_field)
            false
          end

          def itsm_application_user
            ::Account.current.features_included?(:cmdb) ? ['application_user'] : []
          end

          def itsm_reply_emails
            ::Workspace.bound_identifier.from_emails
          end

          def itsm_department_list
            Itil::Department.get_departments.collect { |dept| [dept[0], dept[1]] }
          end

          def itsm_catalog_items
            Catalog::Item.get_catalog_items(::Account.current).collect { |item| item }
          end

          def itsm_all_catalog_items
            ::Workspace.current.catalog_items
          end

          def itsm_approval_options
            Itil::Approval::reverse_approval_key_value_pair
          end

          def itsm_job_titles
            ::User.unique_job_titles(::Account.current).collect { |title| [title, title] }
          end

          def itsm_locations
            Cmdb::Location.get_locations(::Account.current)
          end

          def itsm_requester_group_choices
            Itil::RequesterGroup.get_requester_groups(::Account.current).collect { |c| [c[0], c[1]] }
          end

          def itsm_itil_placeholders?
            ::Account.current.itil_enabled?
          end

          def itsm_source_type_list
            list = []
            has_dispatch_rules = ::User.current&.privilege?(:manage_dispatch_rules)
            has_alert_workflows = ::User.current&.privilege?(:manage_alert_workflows)

            list.concat(::Workflow::TransactionalViewConstants::SOURCE_TYPE_LIST.dup) if has_dispatch_rules

            list << 'alert' if has_alert_workflows
            list
          end

          def itsm_fetch_from_email(act_on, email_from)
            curr_account = ::Account.current || act_on.account
            # since Cmdb::ApplicationUser model doesn't have workspace_id association, only its parent model application has the workspace association.
            current_context = (::Workspace.current || (act_on.is_a?(::Cmdb::ApplicationUser) ? act_on.application.workspace : act_on.workspace)) || curr_account
            current_context.email_configs.find_by(id: email_from)
          end

          def itsm_stage_change_event_config(config)
            flag_enabled = ::Account.current.er_wf_stg_chg_event? || ::Account.current.er_wf_qw_msp?
            flag_enabled && config || []
          end

          def itsm_translate_requester_text(key)
            ::MspI18nUtil.i18n(key)
          end

          def itsm_user_belongs_to_scope?(user, workspace)
            true
          end

          def itsm_set_requester_config(workflow, lookup_choices, labels)
            acts =
              [{
                name: :set_requester,
                value: labels[:action_name],
                domtype: :dropdown,
                choices: [
                  [Va::Action::DEPARTMENT_HEAD, labels[:department_head], 'const'],
                  [Va::Action::REPORTING_MANAGER, I18n.t('user.reporting_manager'), 'const'],
                  lookup_choices,
                ],
                unique_action: true,
              }]
            vm = [::Workflow::WF_MODULES_LIST['ticket'], ::Workflow::WF_MODULES_LIST['change']].include?(workflow.try(:module_id))
            flag_enabled = ::Account.current.er_wf_set_req? || ::Account.current.er_wf_qw_msp?
            (flag_enabled && vm) && acts || []
          end

          def itsm_set_request_for_config(workflow, lookup_choices, labels)
            acts =
              [{
                name: :set_request_for,
                value: labels[:action_name],
                domtype: :dropdown,
                choices: [
                  [Va::Action::DEPARTMENT_HEAD, labels[:department_head], 'const'],
                  [Va::Action::REPORTING_MANAGER, I18n.t('user.reporting_manager'), 'const'],
                  lookup_choices,
                ],
                unique_action: true,
              }]
            vm = ::Workflow::WF_MODULES_LIST['ticket'] == workflow.try(:module_id)
            flag_enabled = ::Account.current.er_wf_set_req? || ::Account.current.er_wf_qw_msp?
            (flag_enabled && vm) && acts || []
          end

          def itsm_catalog_items_filter
            ::Workspace.current.catalog_items.active.order(:name).pluck(:id, :name)
          end

          def itsm_catalog_categories_filter
            Catalog::Category.get_catalog_categories(::Account.current).collect { |item| item }
          end
        end
      end
    end
  end
end
