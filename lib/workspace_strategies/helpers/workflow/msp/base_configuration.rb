# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Workflow
      module Msp
        module BaseConfiguration
          extend Va::WorkflowStrategyHelperMethods
          extend LookupDataHelperMethods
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

          def msp_can_populate_value?
            @can_populate_value = service_catalog?
          end

          def msp_workspace_data
            true
          end

          def msp_lookup_init_data(lf_field:, module_name:, wf_values:, any:)
            entity_metadata = lookup_entity_metadata(lf_field.data_source, wf_values, { include_workspace_data: msp_workspace_data }).values
            wf_values.each { |val| entity_metadata.push({ id: any[0], name: any[1] }) if val == Va::WfAutomationDefinition::BLANK_VALUE }
            entity_metadata
          end

          def msp_department_event_options(department_list_choices:, any:, none:)
            [:department_id_value, I18n.t('observer_events.department_is_updated'), :autocomplete_multiple_select, [], 2, { data_url: '/search/autocomplete/departments' }]
          end

          def msp_job_title_filter_options(_job_title_choices)
            @msp_job_title_filter_options ||= { domtype: :text, operatortype: :text, choices: [] }
          end

          def msp_location_filter_options(_location_choices)
            @msp_location_filter_options ||= { domtype: :autocomplete_multiple_select, operatortype: :multi_dropdown, data_url: '/api/_/search/autocomplete/locations', choices: [] }
          end

          def msp_requester_group_filter_options(_requester_groups_choices)
            @msp_requester_group_filter_options ||= { domtype: :autocomplete_multiple_select, operatortype: :multi_dropdown, data_url: '/api/_/requester_groups/autocomplete', choices: [] }
          end

          def msp_department_filter_options(_department_list_choices)
            { name: :dept_ids, value: I18n.t('department_name'), operatortype: :multi_dropdown, domtype: :autocomplete_multiple_select, choices: [], data_url: '/search/autocomplete/departments' }
          end

          def msp_entity_meta_data(agent_records:)
            entity_metadata = {}
            return entity_metadata if agent_records.blank?

            user_records = agent_records.map(&:user)
            entity_metadata[:agents] = entity_metadata_for_records(user_records, { include_workspace_data: msp_workspace_data })
            entity_metadata[:note_agents] = entity_metadata[:agents].each_with_object({}) do |(_agent_id, agent_metadata), result|
              result["#{agent_metadata[:name]} <#{agent_metadata[:email]}>"] = agent_metadata
            end
            entity_metadata
          end

          def msp_workspace_info; end

          def msp_agent_group(node)
            node
          end

          def msp_workspace_filters(filter_hash:, options:)
            return unless check_global_workspace?

            add_workspace_filters(filter_hash, options)
          end

          def msp_send_email_to_choices
            [
              [Va::Action::REPORTING_MANAGER, I18n.t("user.reporting_manager")],
              [Va::Action::TKT_CC_USERS, I18n.t("admin.workflow.tkt_cc_users")],
              [Va::Action::REPLY_CC_USERS, I18n.t("admin.workflow.reply_cc_users")],
              [Va::Action::ALL_CC_USERS, I18n.t("admin.workflow.all_cc_users")],
              [Va::Action::EVENT_PERFORMER, I18n.t("admin.workflow.event_performer")]
            ]
          end

          def msp_sharer_choices
            [
              [Va::Action::REPORTING_MANAGER, I18n.t("user.reporting_manager")],
              [Va::Action::REPLY_CC_USERS, I18n.t("admin.workflow.reply_cc_users")],
              [Va::Action::ALL_CC_USERS, I18n.t("admin.workflow.all_cc_users")],
              [Va::Action::EVENT_PERFORMER, I18n.t("admin.workflow.event_performer")],
              [Va::Action::ASSIGNEE_OF_TASKS, I18n.t('js_translations.workflows.assignee_of_tasks')]
            ]
          end

          def msp_lookup_restriction?(field)
            field.all_lookup_field? && check_global_workspace? && Va::WorkflowStrategyHelperMethods::MSP_GLOBAL_WORKSPACE_RESTRICT_LOCAL_LOOKUP.include?(LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source])
          end

          def msp_application_user
            @msp_application_user ||= []
          end

          def msp_reply_emails
            # Global workflow - only global config
            # Local workflow - All global + current local config
            reply_emails = ::Account.current.email_configs.exclude_archived_ws.where(workspace_id: ::Workspace.current.workspace_condition)

            email_formatter =
              if ::Account.current.features_included?(:personalized_email_replies)
                ->(email) { [email.id, email.friendly_email_personalize(::User.current&.name)] }
              else
                ->(email) { [email.id, email.friendly_email] }
              end

            reply_emails = reply_emails.map(&email_formatter).sort
            reply_emails.presence || [[nil, "support@#{::Account.current.full_domain}"]]
          end

          def msp_department_list
            @msp_department_list ||= []
          end

          def msp_catalog_items
            return [] unless service_catalog?
            Account.current.catalog_items.published_items.accessible_to_client(construct_applicable_to_workspace_id(::Workspace.current.display_id)).order(:name).pluck(:id, :name)
          end

          def msp_all_catalog_items
            Account.current.catalog_items.accessible_to_client(construct_applicable_to_workspace_id(::Workspace.current.display_id))
          end

          def msp_approval_options
            return [] unless service_catalog?
            Itil::Approval::reverse_approval_key_value_pair
          end

          def msp_job_titles
            @msp_job_titles ||= []
          end

          def msp_locations
            @msp_locations ||= []
          end

          def msp_requester_group_choices
            @msp_requester_group_choices ||= []
          end

          def msp_itil_placeholders?
            false
          end

          def msp_source_type_list
            @msp_source_type_list ||= ::Workflow::TransactionalViewConstants::MSP_SOURCE_TYPE_LIST
          end

          def msp_fetch_from_email(act_on, email_from)
            # fetching from_email config based on Account context
            # since in MSP emails configs are moved to account scope.
            curr_account = ::Account.current || act_on.account
            curr_account.email_configs.find_by(id: email_from)
          end

          def msp_stage_change_event_config(config)
            @_msp_stage_change_event_config ||= []
          end

          def msp_translate_requester_text(key)
            ::MspI18nUtil::MSP_I18N_KEY_MAP[key] && (key = ::MspI18nUtil::MSP_I18N_KEY_MAP[key])
            I18n.t(key)
          end

          def msp_user_belongs_to_scope?(user, workspace)
            user.belongs_to_workspace?(workspace)
          end

          def msp_set_requester_config(workflow, lookup_choices, labels)
            acts =
              [{
                name: :set_requester,
                value: I18n.t('admin.workflow.set_requester_msp'),
                domtype: :dropdown,
                choices: [
                  [Va::Action::REPORTING_MANAGER, I18n.t('user.reporting_manager'), 'const'],
                  lookup_choices,
                ],
                unique_action: true,
              }]
            vm = [::Workflow::WF_MODULES_LIST['ticket'], ::Workflow::WF_MODULES_LIST['change']].include?(workflow.try(:module_id))
            (::Account.current.er_wf_qw_msp? && vm) && acts || []
          end

          def msp_set_request_for_config(workflow, lookup_choices, labels)
            return [] unless service_catalog?
            acts =
              [{
                name: :set_request_for,
                value: labels[:action_name],
                domtype: :dropdown,
                choices: [
                  [Va::Action::REPORTING_MANAGER, I18n.t('user.reporting_manager'), 'const'],
                  lookup_choices,
                ],
                unique_action: true,
              }]
            vm = ::Workflow::WF_MODULES_LIST['ticket'] == workflow.try(:module_id)
            flag_enabled = ::Account.current.er_wf_set_req? || ::Account.current.er_wf_qw_msp?
            (flag_enabled && vm) && acts || []
          end

          def msp_catalog_items_filter
            ::Account.current.catalog_items.accessible_to_client(construct_applicable_to_workspace_id(::Workspace.current.display_id)).active.order(:name).pluck(:id, :name)
          end

          def msp_catalog_categories_filter
            ::Account.current.catalog_categories.client_applicable(construct_applicable_to_workspace_id(::Workspace.current.display_id)).distinct.order(:name).pluck(:id, :name)
          end
        end
      end
    end
  end
end
