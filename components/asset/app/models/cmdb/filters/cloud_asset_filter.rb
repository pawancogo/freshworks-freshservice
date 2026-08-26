# frozen_string_literal: true
module Cmdb
  module Filters
    class CloudAssetFilter < Wf::Filter
      include Cmdb::CmdbHelper
      include Asset::AssetFilter

      def deserialize_from_params(params)
        set_var_from_params(params)
        alter_field_names_in_filter_condition(query_hash) if query_hash.present?
        construct_filter_condition
        self
      end

      def results
        construct_table_joins
        scoper = filter_name.eql?('trash') ? Cmdb::ConfigItem.cloud_assets.inactive : Cmdb::ConfigItem.cloud_assets.active
        scoper.where(@sql_conditions).joins(@query_joins).order(@order_clause).preload(preloads).paginate(page: page, per_page: per_page)
      end

      def definition
        @definition ||= begin
          defs = {}
          # default fields
          default_column_containers = Cmdb::CmdbHelper.default_columns_container_by_token
          default_column_containers.each do |token, cont|
            defs[token.to_sym] = { container: cont }.merge(get_all_operators_for(cont).map { |op| [op, cont] }.to_h )
          end
          append_custom_field_operators(defs)
          defs
        end
      end

      private

      attr_reader :order_by, :order_type, :asset_type, :query_hash, :filter_name, :page, :per_page, :preloads

      def set_var_from_params(params)
        @order_by = params[:order_by] || AssetConstants::DEFAULT_ORDER_BY.to_s
        @order_type = params[:order_type] || AssetConstants::DEFAULT_ORDER_TYPE
        asset_type_id = params[:asset_type_id] || Cmdb::CiType.cloud.id
        @asset_type = Cmdb::CiType.find_from_cache(id: asset_type_id)
        @query_hash = params[:query_hash] || []
        @filter_name = Cloud::CloudConstants::STATIC_VIEWS_TO_DEFAULT_FILTER_NAME[params[:filter_name]] || 'all_assets'
        @page = params[:page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]
        @per_page = params[:per_page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
        @preloads = params[:preload]
      end

      def append_custom_field_operators(defs)
        level_fields = get_all_level_fields(asset_type).values.flatten
        level_fields.each do |lf|
          level_field_cond = level_field_condition(lf).to_sym
          container = FIELD_DOM_TYPE_TO_FILTER_CONTAINER[lf.dom_type.to_sym]
          defs[level_field_cond] = { container: container }.merge( get_all_operators_for(container).map { |op| [op, container] }.to_h )
          if lf.field_type == 'nested_field'
            lf.nested_fields.each do |nf|
              nested_field_cond = level_field_condition(nf).to_sym
              defs[nested_field_cond] = defs[level_field_cond]
            end
          end
        end
      end

      def level_field_condition(field)
        "#{field.table_name}.#{field.column_name}"
      end

      def construct_table_joins
        @sql_conditions = sql_conditions
        @query_joins = ''
        Cmdb::Filters::CustomAssetFilter::JOIN_TABLES.each do |table_name|
          @query_joins += send("#{table_name}_join", @query_joins, 'INNER') if @sql_conditions[0].include?(table_name)
        end
        order_clause_joins
      end

      def order_clause_joins
        if order_by_base_field?
          @order_clause = { "cmdb_config_items.#{order_by}" => order_type }
        elsif order_by_default_association_field?
          join_info = Cloud::CloudConstants::ASSOCIATION_INFO[order_by.to_sym]
          @query_joins += " left join #{join_info[:table_name]} on cmdb_config_items.#{join_info[:base_col]} = #{join_info[:table_name]}.#{join_info[:join_col]} and cmdb_config_items.account_id = #{join_info[:table_name]}.account_id"
          @order_clause = { "#{join_info[:table_name]}.#{join_info[:column_name]}" => order_type }
        else # custom level_field
          order_clause_for_custom_field
        end
      end

      def order_clause_for_custom_field
        order_by_field = Cmdb::CiTypeField.find_by(name: order_by) || Cmdb::NestedField.find_by(name: order_by)
        if order_by_default_aws_account?(order_by_field)
          @query_joins += send('aws_account_join', @query_joins)
          order_by_column = 'aws_accounts.name'
        else
          @query_joins += send("#{order_by_field.table_name}_join", @query_joins).to_s
          order_by_column = "#{order_by_field.table_name}.#{order_by_field.column_name}"
        end
        @order_clause = { order_by_column => order_type }
      end

      def order_by_default_aws_account?(order_by_field)
        order_by_field.respond_to?(:field_type) && order_by_field.field_type == 'default_aws_account'
      end

      def construct_filter_condition
        if query_hash.present?
          @query_hash.delete_if { |query| query[:condition] == 'ci_type_id' } # ci_type_id condition is taken care in below line by having child asset types, so removing here to avoid same conditions with ci_type_id.
          @query_hash.push(Cmdb::Filters::CustomAssetFilter.ci_type_id_in_condition(asset_type.visible_subtree_ids))
        else
          @query_hash = default_filter(filter_name)
        end
        query_hash.each do |filter|
          sanitize_filter_value(filter)
          add_condition(filter['condition'], filter['operator'].to_sym, (filter['value'].is_a?(Proc) ? filter['value'].call : filter['value']))
        end
      end

      def default_filter(filter_name)
        filter = Cmdb::Filters::DefaultAssetFilter.find_by(filter_name: filter_name)
        filter.conditions.dup
      end

      def order_by_base_field?
        Cloud::CloudConstants::SORTABLE_BASE_FIELDS.include?(order_by)
      end

      def order_by_default_association_field?
        Cloud::CloudConstants::ASSOCIATION_INFO.key?(order_by.to_sym)
      end

      def sanitize_filter_value(filter)
        filter[:value] = filter[:value].join(',') if filter[:value].is_a?(Array) # wf expects in commma separated values instead of array
      end
    end
  end
end
