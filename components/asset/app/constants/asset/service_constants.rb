# frozen_string_literal: true
module Asset
  module ServiceConstants
    extend self

    def base_services_features
      @@base_services_features ||= %i(cmdb display_alert_management service_awareness).freeze
    end

    def services_features
      @@services_features ||= %i(cmdb alert_management service_awareness).freeze
    end

    def filterable_fields
      @@filterable_fields ||= %w(asset_type_id created_at department_id location_id asset_state user_id agent_id name asset_tag group_id health updated_at impact).freeze
    end

    def allowed_date_filters
      @@allowed_date_filters ||= %i[today filter this_week this_month yesterday six_months two_months constraint_key].freeze
    end

    def sortable_base_fields
      @@sortable_base_fields ||= %w(id display_id created_at updated_at name impact health).freeze
    end

    def associated_order_by
      @@associated_order_by ||= %w(group_name agent_name asset_type_id).freeze
    end

    def association_info
      @@association_info ||= {
        ci_type_name: {
          table_name: 'cmdb_ci_types',
          base_col: 'ci_type_id',
          join_col: 'id',
          order_by: 'label'
        },
        group_name: {
          table_name: 'groups',
          base_col: 'group_id',
          join_col: 'id',
          order_by: 'name'
        },
        agent_name: {
          table_name: 'users',
          base_col: 'agent_id',
          join_col: 'id',
          order_by: 'name'
        }
      }.deep_freeze
    end

    HEALTH_FIELD = 'health'
  end
end
