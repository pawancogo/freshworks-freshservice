# frozen_string_literal: true

module Csat
  class FilterContacts
    attr_accessor :survey_trigger

    def initialize(survey_trigger)
      @survey_trigger = survey_trigger
    end

    def filter_records
      condition_data = @survey_trigger.condition_data
      return scoper if condition_data.blank?
      @match_type = condition_data.keys.first
      conditions = condition_data[@match_type]
      filtered_conditions, includes = process_conditions(conditions)
      # Apply SQL filters to the scope
      scope = apply_sql_filters(scoper, @match_type)
      return scope if filtered_conditions.empty?
      users = []
      scope.includes(includes).find_each(batch_size: Constants::CONTACT_FETCH_BATCH_LIMIT) { |user| users << user.id if user_satisfied?(user, @match_type, filtered_conditions) }
      users
    end

    private

    def scoper
      return Account.current.public_send(audience_scope).active(true) if Account.current.itsm_csat_filter_contacts?
      Account.current.public_send(audience_scope)
    end

    def audience_scope
      @audience_scope ||= Constants::AUDIENCE_MAPPING.fetch(survey_trigger.audience, :contacts)
    end

    def process_conditions(conditions)
      filtered_conditions = []
      includes = [:flexifield]
      field_checkbox_names = fetch_contact_checkbox_fields
      # Pre-calculate for SQL optimization decision:
      # We can only use SQL optimization for group_ids when it's safe to do so.
      # For 'any' (OR) match type with other conditions, SQL filtering would incorrectly
      # exclude users who might match other conditions but not the group_ids condition.
      @has_non_group_conditions = conditions.any? { |cond| cond['name'] != 'group_ids' }
      conditions.each do |condition|
        processed_condition = process_condition_data(condition, includes, field_checkbox_names)
        filtered_conditions << processed_condition if processed_condition
      end
      [filtered_conditions, includes]
    end

    def process_condition_data(condition, includes, field_checkbox_names)
      field_name = condition['name']
      return if field_name.start_with?('cf') && custom_field_present?(field_name)
      condition['evaluate_on'] = :user
      case field_name
      when 'department_ids'
        condition['value'] = condition['value'].map { |dept| dept['id'] } if condition['value']
        includes << :department_users
      when 'reporting_manager_id'
        condition['value'] = condition['value'].is_a?(Array) ? condition['value'].map { |reporting_manager| reporting_manager['id'].to_s } : condition['value']['id'].to_s if condition['value']
      when 'group_ids'
        group_ids = condition['value']
        # Only use SQL optimization if safe:
        # - For 'any' (OR) match type with other conditions, SQL filtering would incorrectly
        #   exclude users who might match other conditions but not the group_ids condition.
        # - SQL optimization is safe for 'all' (AND) or when group_ids is the only condition.
        can_use_sql_optimization = group_ids.present? && !(@match_type == 'any' && @has_non_group_conditions)
        if can_use_sql_optimization
          @group_ids_sql_filters ||= {}
          operator = condition['operator']
          @group_ids_sql_filters[operator] ||= []
          @group_ids_sql_filters[operator].concat(group_ids)
          return
        end
        if audience_scope.eql?(:contacts)
          includes << :requester_groups
          condition['name'] = 'wf_requester_groups'
        else
          includes << :groups
        end
      end
      return condition unless field_checkbox_names.include?(condition['name'])
      condition['operator'] = condition.delete('value')
      condition
    end

    def user_satisfied?(user, match_type, filtered_conditions)
      return true if filtered_conditions.empty?
      RuleEngine::NestedCondition.new(user, match_type.to_sym).process_block(filtered_conditions)
    end

    def fetch_contact_checkbox_fields
      contact_checkbox_fields = contact_fields.select { |field| !field.column_name.eql?('default') && field.field_type.eql?(:custom_checkbox) }.map(&:name)
      contact_checkbox_fields |= Constants::USER_DEFAULT_CHECKBOX_FIELDS # default fields
      contact_checkbox_fields
    end

    def custom_field_present?(field_name)
      !contact_fields.detect { |field| field.name.eql?(field_name) }
    end

    def contact_fields
      @contact_fields ||= Account.current.contact_form.contact_fields_from_cache
    end

    def apply_sql_filters(scope, match_type)
      return scope if @group_ids_sql_filters.blank?
      in_group_ids = @group_ids_sql_filters['includes']&.uniq
      not_in_group_ids = @group_ids_sql_filters['does_not_include']&.uniq
      if audience_scope.eql?(:contacts)
        apply_requester_group_filter(scope, in_group_ids, not_in_group_ids, match_type)
      else
        apply_agent_group_filter(scope, in_group_ids, not_in_group_ids, match_type)
      end
    end

    def apply_requester_group_filter(scope, in_group_ids, not_in_group_ids, match_type)
      return apply_requester_group_filter_any(scope, in_group_ids, not_in_group_ids) if match_type == 'any'
      scope = scope.where(in_requester_groups_condition(in_group_ids)) if in_group_ids.present?
      scope = scope.where(not_in_requester_groups_condition(not_in_group_ids)) if not_in_group_ids.present?
      scope
    end

    def apply_requester_group_filter_any(scope, in_group_ids, not_in_group_ids)
      conditions = []
      conditions << in_requester_groups_condition(in_group_ids) if in_group_ids.present?
      conditions << not_in_requester_groups_condition(not_in_group_ids) if not_in_group_ids.present?
      scope.where(conditions.join(' OR '))
    end

    def apply_agent_group_filter(scope, in_group_ids, not_in_group_ids, match_type)
      return apply_agent_group_filter_any(scope, in_group_ids, not_in_group_ids) if match_type == 'any'
      scope = scope.where(in_agent_groups_condition(in_group_ids)) if in_group_ids.present?
      scope = scope.where(not_in_agent_groups_condition(not_in_group_ids)) if not_in_group_ids.present?
      scope
    end

    def apply_agent_group_filter_any(scope, in_group_ids, not_in_group_ids)
      conditions = []
      conditions << in_agent_groups_condition(in_group_ids) if in_group_ids.present?
      conditions << not_in_agent_groups_condition(not_in_group_ids) if not_in_group_ids.present?
      scope.where(conditions.join(' OR '))
    end

    def in_requester_groups_condition(group_ids)
      <<-SQL.squish
        EXISTS (
          SELECT 1 FROM itil_requester_group_mappings
          WHERE itil_requester_group_mappings.requester_id = users.id
          AND itil_requester_group_mappings.account_id = #{Account.current.id}
          AND itil_requester_group_mappings.group_id IN (#{group_ids.join(',')})
        )
      SQL
    end

    def not_in_requester_groups_condition(group_ids)
      <<-SQL.squish
        NOT EXISTS (
          SELECT 1 FROM itil_requester_group_mappings
          WHERE itil_requester_group_mappings.requester_id = users.id
          AND itil_requester_group_mappings.account_id = #{Account.current.id}
          AND itil_requester_group_mappings.group_id IN (#{group_ids.join(',')})
        )
      SQL
    end

    def in_agent_groups_condition(group_ids)
      <<-SQL.squish
        EXISTS (
          SELECT 1 FROM agent_groups
          WHERE agent_groups.user_id = users.id
          AND agent_groups.account_id = #{Account.current.id}
          AND agent_groups.group_id IN (#{group_ids.join(',')})
        )
      SQL
    end

    def not_in_agent_groups_condition(group_ids)
      <<-SQL.squish
        NOT EXISTS (
          SELECT 1 FROM agent_groups
          WHERE agent_groups.user_id = users.id
          AND agent_groups.account_id = #{Account.current.id}
          AND agent_groups.group_id IN (#{group_ids.join(',')})
        )
      SQL
    end
  end
end
