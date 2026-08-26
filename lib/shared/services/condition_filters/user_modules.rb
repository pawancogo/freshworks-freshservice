# frozen_string_literal: true
module Shared
  module Services
    module ConditionFilters
      class UserModules < Shared::Services::ConditionFilters::Base
        private

        def user_association_fields_hash
          field_hash = {}
          field_hash[:role_ids] = -> { { name: 'role_ids', label: I18n.t('agent.roles'), field_type: 'multiselect_choicelist', dom_type: 'dropdown_blank', choices: roles_choices } }
          field_hash[:group_ids] = -> { { name: 'group_ids', label: I18n.t('admin.groups'), field_type: 'multiselect_choicelist', dom_type: 'dropdown_blank', choices: agent_group_choices } }
          field_hash[:requester_group_ids] = -> { { name: 'requester_group_ids', label: I18n.t('admin.groups'), field_type: 'multiselect_choicelist', dom_type: 'dropdown_blank', choices: requester_group_choices } }
          field_hash[:department_ids] = -> { { name: 'department_ids', label: (Account.current.features_included?(:msp_plugin) ? I18n.t('user.department_msp') : I18n.t('user.department')), field_type: 'multiselect_choicelist', dom_type: 'dropdown_blank', choices: {} } }
          field_hash[:reporting_manager_id] = -> { { name: 'reporting_manager_id', label: I18n.t('user.reporting_manager'), field_type: 'choicelist', dom_type: 'dropdown_blank', choices: {} } }
          field_hash
        end

        def roles_choices
          Roles::Services::PublicInterface.new.admin_and_data_roles_name_by_id
        end

        def agent_group_choices
          Groups::Services::PublicInterface.new.agent_groups_name_by_id
        end

        def requester_group_choices
          Groups::Services::PublicInterface.new.requester_groups_name_by_id
        end
      end
    end
  end
end
