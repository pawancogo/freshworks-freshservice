# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Workflow
      module Itsm
        module TicketConfiguration
          extend Va::WorkflowStrategyHelperMethods
          extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
          extend BaseConfiguration
          extend self

          private

          def allowed_keys
            @allowed_keys ||= (BaseConfiguration.send(:allowed_keys) + %i(ticket_event_data supported_ticket_type?
              ticket_filter_data ticket_contact_filter_names ticket_action_for shared_entity_ticket_action_for
            )).freeze
          end

          def itsm_ticket_event_data(event_name, options: {})
            case event_name
              when :requested_item_added
                populate_node_choice([:requested_item_added, :requested_item_added, :dropdown, options[:catalog_items], 1])
              when :requested_item_field
                [:requested_item_field, :requested_item_field, :dropdown, [[:update, I18n.t('ticket.updated')]], 1]
              when :any_requested_item_added
                [:any_requested_item_added, :any_requested_item_added, :label, nil, 0]
              when :ticket_type
                [:ticket_type, :type, :dropdown, [ ['--', I18n.t('any_val.any_ticket_type')] ].concat(options[:ticket_types]), 2]
              when :approval_status
                [:approval_status, :approval_status_changed, :dropdown, [options[:any]].concat(options[:approval_options]), 2]
            end
          end

          def itsm_supported_ticket_type?(_ticket_type)
            true
          end

          def itsm_ticket_filter_data(filter_name, options: {})
            case filter_name
              when :workspace_id
                workflow_workspace_data(options)[:condition]
              when :ticket_type
                { name: :ticket_type, value: I18n.t('ticket.type'), domtype: :dropdown, choices: options[:ticket_types], operatortype: :multi_select_choicelist }
              when :service_request_cost
                { name: :service_request_cost, value: I18n.t('ticket.service_cost'), place_holder: I18n.t('catalog.item.cost'), domtype: :number, operatortype: :hours }
              when :approval_status
                { name: :approval_status, value: I18n.t('ticket.service_approval'), operatortype: :multi_select_choicelist, domtype: :dropdown, choices: options[:approval_options] }
              when :requested_catalog_items
                populate_node_choice({ name: :requested_catalog_items, value: I18n.t('ticket.requested_items'), domtype: :multiple_select_subconditions, place_holder: I18n.t('dispatch.add_catalog_items'), choices: fetch(:catalog_items_filter), operatortype: :listArray })
              when :requested_catalog_categories
                populate_node_choice({ name: :requested_catalog_categories, value: I18n.t('ticket.service_category'), domtype: :multiple_select, place_holder: I18n.t('dispatch.add_category_items'), choices: fetch(:catalog_categories_filter), operatortype: :listArray })
              when :freddy_suggestion
                { name: :freddy_suggestion, value: I18n.t('admin.workflow.freddy_suggestion'), domtype: :dropdown, operatortype: :freddy_suggest, choices: freddy_suggestion }
              when :wf_department_head
                { name: :wf_department_head, value: ::Account.current.msp_enabled? ? I18n.t('itil.departments.department_head_msp') : I18n.t('itil.departments.department_head'), domtype: :dropdown, choices: [options[:none], [-1, I18n.t('admin.workflow.type_to_search_users')]], operatortype: :multi_select_choicelist }
              when :portal
                {
                  name: :source_portal_id,
                  value: I18n.t('js_translations.business_rules.filter_component.portal'),
                  domtype: :dropdown,
                  choices: ::Account.current.portals.pluck(:id, :name),
                  operatortype: :multi_select_choicelist
                }
            end
          end

          def itsm_ticket_contact_filter_names
            @itsm_ticket_contact_filter_names ||= %w(requester requested_for).deep_freeze
          end

          def itsm_ticket_action_for(action_name, options: {})
            case action_name
              when :ticket_type
                { name: :ticket_type, value: I18n.t('set_type_as'), domtype: :dropdown, choices: options[:ticket_types_for_action], unique_action: true }
              when :workspace_id
                workflow_workspace_data(options)[:action]
              when :send_approval_mail
                send_approval_mail(options)
              when :add_responder_group
                { name: :add_responder_group, value: I18n.t('add_responder_group'), domtype: :multiple_select, choices: (::Group.responder_groups.pluck(:id, :name)), unique_action: true }
            end
          end

          def itsm_shared_entity_ticket_action_for(action_name, options: {})
            case action_name
              when :department_id
                { name: :department_id, value: ::Account.current.msp_enabled? ? I18n.t('dispatch.set_department_msp') : I18n.t('dispatch.set_department'), unique_action: true }.merge(action_dep_hash(options))
              when :share_ticket_with
                { name: :share_ticket_with, value: I18n.t('dispatch.share_ticket_with'), domtype: :multiple_select, choices: options[:add_sharer_choices], unique_action: true }
              when :send_email_to
                { name: :send_email_to, value: I18n.t('dispatch.send_email_to'), domtype: :email_select, choices: options[:send_email_to_choices], from_email_choices: options[:reply_emails] }
            end
          end
        end
      end
    end
  end
end
