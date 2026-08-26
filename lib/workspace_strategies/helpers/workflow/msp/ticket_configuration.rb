# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Workflow
      module Msp
        module TicketConfiguration
          extend Va::WorkflowStrategyHelperMethods
          extend LookupDataHelperMethods
          extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
          extend BaseConfiguration
          extend self

          private

          def allowed_keys
            @allowed_keys ||= (BaseConfiguration.send(:allowed_keys) + %i(ticket_event_data supported_ticket_type?
              ticket_filter_data ticket_contact_filter_names ticket_action_for shared_entity_ticket_action_for
            )).freeze
          end

          def msp_ticket_event_data(event_name, options: {})
            return unless service_catalog?
            case event_name
              when :requested_item_added
                [:requested_item_added, :requested_item_added, :dropdown, options[:catalog_items], 1]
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

          def msp_supported_ticket_type?(ticket_type)
            if service_catalog?
              ticket_type == TicketConstants::INCIDENT || ticket_type == TicketConstants::SERVICE_REQUEST
            else
              ticket_type == TicketConstants::INCIDENT
            end
          end

          def msp_ticket_filter_data(filter_name, options: {})
            return unless service_catalog?
            case filter_name
              when :workspace_id
                workspace = workflow_workspace_data(options)[:condition]
                workspace[:value] = 'Client' if workspace.present?
                workspace
              when :ticket_type
                { name: :ticket_type, value: I18n.t('ticket.type'), domtype: :dropdown, choices: options[:ticket_types], operatortype: :multi_select_choicelist }
              when :service_request_cost
                { name: :service_request_cost, value: I18n.t('ticket.service_cost'), place_holder: I18n.t('catalog.item.cost'), domtype: :number, operatortype: :hours }
              when :approval_status
                { name: :approval_status, value: I18n.t('ticket.service_approval'), operatortype: :multi_select_choicelist, domtype: :dropdown, choices: options[:approval_options] }
              when :requested_catalog_items
                { name: :requested_catalog_items, value: I18n.t('ticket.requested_items'), domtype: :multiple_select_subconditions, place_holder: I18n.t('dispatch.add_catalog_items'), choices: fetch(:catalog_items_filter), operatortype: :listArray }
              when :requested_catalog_categories
                { name: :requested_catalog_categories, value: I18n.t('ticket.service_category'), domtype: :multiple_select, place_holder: I18n.t('dispatch.add_category_items'), choices: fetch(:catalog_categories_filter), operatortype: :listArray }
            end
          end

          def msp_ticket_contact_filter_names
            return %w(requester).freeze unless service_catalog?
            %w(requester requested_for).freeze
          end

          def msp_ticket_action_for(action_name, options: {})
            return unless service_catalog?
            case action_name
              when :ticket_type
                { name: :ticket_type, value: I18n.t('set_type_as'), domtype: :dropdown, choices: options[:ticket_types_for_action], unique_action: true }
              when :send_approval_mail
                send_approval_mail(options)
            end
          end

          def msp_shared_entity_ticket_action_for(action_name, options: {})
            return if check_global_workspace?

            case action_name
              when :department_id
                { name: :department_id, value: ::Account.current.msp_enabled? ? I18n.t('dispatch.set_department_msp') : I18n.t('dispatch.set_department'), unique_action: true, domtype: :dropdown_blank, data_url: '/search/autocomplete/departments', choices: [] }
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
