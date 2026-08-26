# frozen_string_literal: true
module Asset
  module ServicesFilterHelper
    def construct_filter_params(query_hash)
      # Constructs FreshQuery queries to filter CIs based on given query_hash
      # sample query_hash:
      #
      # query_hash: [
      # { "condition": "asset_type_id", "operator": "is_in", "value": [1, 2] },
      # { "condition": "impact", "operator": "is_in", "value": ["low", "medium", "high"] },
      # { "condition": "health", "operator": "is_in", "value": ["operational", "needs_attention"] },
      # { "condition": "name", "operator": "is_in", "value": ["AWS Service", "Backup Server"] },
      # { "condition": "asset_tag", "operator": "is_in", "value": ["ASSET-123"] },
      # { "condition": "department_id", "operator": "is_in", "value": [1, 2] },
      # { "condition": "location_id", "operator": "is_in", "value": [1, 2] },
      # { "condition": "user_id", "operator": "is_in", "value": [1, 2] },
      # { "condition": "agent_id", "operator": "is_in", "value": [1, 2] },
      # { "condition": "group_id", "operator": "is_in", "value": [1, 2] }
      # ]
      #
      # For named filters in date-time fields like created_at and updated_at,
      # sample query_hash:
      #
      # query_hash: [
      # { "condition": "created_at", "operator": "is_greater_than", "value": "today" },
      # { "condition": "updated_at", "operator": "is_greater_than", "value": "this_week" }
      # ]
      #
      # Custom date range is also supported for date-time fields like created_at and updated_at,
      # sample_query_hash:
      # query_hash: [
      # { "condition": "created_at", "operator": "is_in", "value": { "from":"2022-06-19T00:00:00+05:30", "to":"2022-07-19T00:00:00+05:30" } }
      # ]

      contains_asset_type_id = false
      result = query_hash.each_with_object([]) do |cond, filter_data|
        if cond['value'].present?
          case cond['condition']
          when 'asset_type_id'
            contains_asset_type_id = true
            cond['condition'] = 'ci_type_id'
            ci_type_subtree_ids = Cmdb::CiType.find_from_cache({ id: cond['value'].first }, true).subtree_ids
            filter_data << "(#{cond['condition']}: #{ci_type_subtree_ids.join(',')})"
          when 'impact'
            filter_data << construct_enum_query(cond, Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN)
          when 'health'
            filter_data << construct_enum_query(cond, Cmdb::ConfigItem::HEALTH_TYPE_OPTIONS)
          when 'created_at', 'updated_at'
            filter_data << ::Cmdb::DateFilterHelper.new(cond['condition'], cond['value']).filter
          when 'name', 'asset_tag'
            filter_data << construct_string_query(cond)
          when 'department_id', 'location_id', 'user_id', 'agent_id', 'group_id'
            filter_data << construct_integer_query(cond)
          when 'workspace_id'
            privileged_workspaces = User.current.user_workspaces_for_privileges(privileges).map { |ws| ws.display_id }
            cond['value'] = privileged_workspaces & cond['value']
            filter_data << construct_integer_query(cond) if cond['value'].present?
          else
            # no op. Adding this for SonarQube
          end
        end
      end
      result << "(ci_type_id: #{Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[:services] }, true).subtree_ids.join(',')})" unless contains_asset_type_id
      result.join(' AND ')
    end

    private

    def privileges
      ABILITIES[resource].each_with_object([]) do |privilege, arr|
        arr << privilege.name.to_s if privilege.action == action
      end
    end

    def construct_enum_query(cond, enum_hash)
      result = cond['value'].each_with_object([]) do |val, data|
        data << "#{cond['condition']}: #{enum_hash[val.to_sym]}"
      end
      "(#{result.join(' OR ')})"
    end

    def construct_string_query(cond)
      result = cond['value'].each_with_object([]) do |val, data|
        data << "#{cond['condition']}: '#{val}'"
      end
      "(#{result.join(' OR ')})"
    end

    def construct_integer_query(cond)
      result = cond['value'].each_with_object([]) do |val, data|
        data << "#{cond['condition']}: #{val}"
      end
      "(#{result.join(' OR ')})"
    end
  end
end
