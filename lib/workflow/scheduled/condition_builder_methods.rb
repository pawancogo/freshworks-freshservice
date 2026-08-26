module Workflow
  module Scheduled
    module ConditionBuilderMethods
      SUBCONDITION_FILTER_QUERY_EVALUATE_ON = [:application]
      SUBCONDITION_FILTER_QUERY_FIELDS = %w(software_name)
      SUBCONDITION_EVALUATE_ON = {
        application: :application_user_usage
      }

      def get_joins_hash(module_id)

        consolidated_join_hash = {}
        table_name = Workflow::Scheduled::ExecutionMethods::TABLE_NAME_BY_MODULE[module_id]

        case module_id
        when Workflow::WF_MODULES_LIST['ticket']
          consolidated_join_hash.merge!({
            catalog_requested_items: " inner join catalog_requested_items on
              #{table_name}.id = catalog_requested_items.service_request_id
              and catalog_requested_items.account_id = #{table_name}.account_id",
            users: " inner join users on
              #{table_name}.requester_id = users.id  and users.account_id =
              #{table_name}.account_id ",
            helpdesk_schema_less_tickets: " inner join helpdesk_schema_less_tickets on
              #{table_name}.id = helpdesk_schema_less_tickets.ticket_id
              and #{table_name}.account_id = helpdesk_schema_less_tickets.account_id",
            helpdesk_ticket_states: " inner join helpdesk_ticket_states on
              #{table_name}.id = helpdesk_ticket_states.ticket_id
              and #{table_name}.account_id = helpdesk_ticket_states.account_id",
            flexifields: " inner join flexifields on #{table_name}.id =
              flexifields.flexifield_set_id  and #{table_name}.account_id =
              flexifields.account_id ",
            helpdesk_ticket_ms_values: " inner join helpdesk_ticket_ms_values on #{table_name}.id =
              helpdesk_ticket_ms_values.ticket_id  and #{table_name}.account_id = helpdesk_ticket_ms_values.account_id",
            helpdesk_ticket_bodies: " inner join helpdesk_ticket_bodies on
              #{table_name}.id = helpdesk_ticket_bodies.ticket_id
              and #{table_name}.account_id = helpdesk_ticket_bodies.account_id"
          })

        when Workflow::WF_MODULES_LIST['problem']
          consolidated_join_hash.merge!({
            itil_problem_bodies: " inner join itil_problem_bodies on #{table_name}.id =
              itil_problem_bodies.problem_id  and #{table_name}.account_id =
              itil_problem_bodies.account_id",
            itil_problem_cust_fields: " inner join itil_problem_cust_fields on #{table_name}.id =
              itil_problem_cust_fields.problem_id  and #{table_name}.account_id = itil_problem_cust_fields.account_id"
          })

        when Workflow::WF_MODULES_LIST['change']
          consolidated_join_hash.merge!({
            itil_change_bodies: " inner join itil_change_bodies on #{table_name}.id =
              itil_change_bodies.change_id  and #{table_name}.account_id =
              itil_change_bodies.account_id",
            itil_change_cust_fields: " inner join itil_change_cust_fields on #{table_name}.id =
              itil_change_cust_fields.change_id  and #{table_name}.account_id = itil_change_cust_fields.account_id"
          })

        when Workflow::WF_MODULES_LIST['release']
          consolidated_join_hash.merge!({
            itil_release_bodies: " inner join itil_release_bodies on itil_releases.id =
              itil_release_bodies.release_id  and itil_releases.account_id =
              itil_release_bodies.account_id",
            itil_release_cust_fields: " inner join itil_release_cust_fields on itil_releases.id =
              itil_release_cust_fields.release_id  and itil_releases.account_id = itil_release_cust_fields.account_id"
          })
        when Workflow::WF_MODULES_LIST['applicationuser']
          consolidated_join_hash.merge!({
            users: " inner join users on cmdb_application_users.user_id = users.id  and users.account_id = cmdb_application_users.account_id ",
            itil_department_users: " inner join itil_department_users on users.id = itil_department_users.user_id  and users.account_id = itil_department_users.account_id ",
            itil_requester_group_mappings: " inner join itil_requester_group_mappings on users.id = itil_requester_group_mappings.requester_id  and users.account_id = itil_requester_group_mappings.account_id ",
            cmdb_application_user_additional_data: " inner join cmdb_application_user_additional_data on cmdb_application_user_additional_data.application_user_id = cmdb_application_users.id and cmdb_application_user_additional_data.account_id = cmdb_application_users.account_id ",
            contact_field_data: " inner join contact_field_data on cmdb_application_users.user_id = contact_field_data.user_id  and cmdb_application_users.account_id = contact_field_data.account_id "
          })
        when :configitem
          return { } # To be implemented

        when :ittask
          return { } # To be implemented
        else
          consolidated_join_hash.merge!(
            users: " inner join users on
              #{table_name}.requester_id = users.id  and users.account_id =
              #{table_name}.account_id "
          )
        end

        consolidated_join_hash
      end
      def filter_query
        query_strings = []
        params = []
        match_type = data.keys.first.to_sym
        cond_operator = (match_type == :any ) ? ' or '.freeze : ' and '.freeze

        # every condition to be built as a RuleEngine::Condition object and to get equivalent query
        workflow_filter_conditions(match_type).each do |cond_obj|
          begin
            cond_query = cond_obj.filter_query
            if cond_query.present?
              query_strings << cond_query.shift
              params = params + cond_query
              # for now the subcondition filter query is implemented for application user workflows, need to implement it generically.
              subcondition_query, subcondition_params = subcondition_filter_query(cond_obj.subconditions, cond_obj.evaluate_on_type) if cond_obj.subconditions && subcondition_supported_field?(cond_obj.key, cond_obj.evaluate_on_type)
              query_strings << subcondition_query if subcondition_query.present?
              params = params + subcondition_params if subcondition_params.present?
            end
          rescue => e
            error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
            Rails.logger.error("scheduled workflow query builder exception: #{Account.current.id} \n#{error_msg}")
            NewRelic::Agent.notice_error(e)
            next
          end
        end
        query_strings.empty? ? [] : ([ query_strings.join(cond_operator) ] + params)
      end

      def workflow_filter_conditions(match_type)
        filter_values = data[match_type]
        @conditions ||= filter_values.collect do |cond_hash|
          evaluate_on = cond_hash[:evaluate_on].to_sym
          Workflow::Scheduled::ConditionFilter.new(cond_hash.symbolize_keys, evaluate_on)
        end
      end

      def subcondition_filter_query(subconditions, evaluate_on)
        query_strings = []
        params = []
        subconditions.each do |_key, subcondition|
          sub_query_strings = []
          subcondition.each do |cond_hash|
            cond_hash[:field_type] = get_field_type(cond_hash[:field_type])
            cond_obj = Workflow::Scheduled::ConditionFilter.new(cond_hash.symbolize_keys, get_subcondition_evaluate_on(evaluate_on))
            cond_query = cond_obj.filter_query
            if cond_query.present?
              sub_query_strings << cond_query.shift
              params = params + cond_query
            end
          end
          query_strings << ((sub_query_strings.size > 1) ? " ( #{sub_query_strings.join(' AND ')} ) " : sub_query_strings[0]) if sub_query_strings.present?
        end
        return "", params if query_strings.empty?
        return ((query_strings.size > 1) ? " ( #{query_strings.join(' OR ')} ) " : query_strings[0]), params
      end

      def subcondition_supported_field?(field, evaluate_on)
        SUBCONDITION_FILTER_QUERY_EVALUATE_ON.include?(evaluate_on) && SUBCONDITION_FILTER_QUERY_FIELDS.include?(field)
      end

      def get_subcondition_evaluate_on(parent_evaluate_on)
        SUBCONDITION_EVALUATE_ON[parent_evaluate_on]
      end

      def get_field_type(field_type)
        Software::ApplicationUserConstants::WORKFLOW_DOM_TYPE_VS_FIELD_TYPE.key?(field_type) ? Software::ApplicationUserConstants::WORKFLOW_DOM_TYPE_VS_FIELD_TYPE[field_type] : field_type
      end

      def build_joins(where_clause, module_id)
        return if where_clause.blank?
        join_clause = ['']
        joins_hash = get_joins_hash(module_id)
        joins_hash.each do |join_table_name, join|
          # where_clause[0] to have query and where_clause[1] to have binding values
          join_clause[0].concat(join) if where_clause[0].include?(join_table_name.to_s)
        end
        join_clause
      end
    end
  end
end
