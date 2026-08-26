# frozen_string_literal: true
module Asset
  module CiElasticSearchMethods

  def self.included(base)
    base.class_eval do
      extend ClassMethods
      base.send :include, InstanceMethods
    end
  end

  module InstanceMethods
    
    INDEXED_CI_ATTRIBUTES = [ :name, :description, :display_id, :ci_type_id, :account_id, :impact, :deleted, :disabled, :department_id, :user_id, :agent_id, :location_id, :group_id, :created_at, :updated_at, :usage_type, :asset_tag, :workspace_id, :device42_id ].freeze
    def indexed_fields_hash
      @indexed_fields_hash ||= begin
        cmdb_indexed_ci_type_fields.inject({}) do |hash, field|
          hash[field.field_type.to_sym] = field.name if field
          hash
        end
      end
    end

    def dont_care_level_fields
      @dont_care_level_fields ||= begin
        cmdb_indexed_ci_type_fields.each_with_object({}) do |field, hash|
          hash[field.table_name] ||= []
          hash[field.table_name] << field.column_name.to_sym if field
          hash
        end
      end
    end

    def indexed_ci_attributes
      INDEXED_CI_ATTRIBUTES
    end

    def cmdb_indexed_ci_type_fields
      ci_type.cmdb_indexed_ci_type_fields
    end

    def aws_account_name  
      val = cmdb_ci_level_1_field&.bigint_ci_01 if cloud? && is_aws?
      account.aws_accounts.find_by(id: val).try(:name) if val
    end

    def aws_region_name
      val = cmdb_ci_level_1_field&.integer_ci_01 if cloud? && is_aws?
      Itil::AwsConstants::REGION_NAMES_BY_ID[val] if val
    end

    private

    def es_index_fields_changed?
      begin
        return es_model_changes
      rescue => e
        NewRelic::Agent.notice_error(e, {description: "For ACCOUNT ID => #{account_id}, ConfigItem ID => #{id}"})
        true
      end
    end

      def es_model_changes
        return true if  @disable_changed || (model_changes && (indexed_ci_attributes & model_changes.keys).any?)
        (0..ci_type.ancestry_depth).each do |i| 
            level_obj = send("cmdb_ci_level_#{i}_field")
            level_obj_keys = level_obj ? level_obj.model_changes.keys : []          
            next unless level_obj_keys.present?
            return true if (i == 0) ? ((level_obj_keys & level_obj.associative_fields).any? || (level_obj_keys & es_fields_to_update(i)).any?) : (level_obj_keys & es_fields_to_update(i)).any?
        end
        false
      end
  end

  module ClassMethods
    def search_assets_from_service(account, ci_type, page, search_data_hash, user_id, exact_match, inclusions, uuid = nil, per_page = 50)
      account_id = account.id
      user = User.current
      params = build_search_params(account_id, search_data_hash, exact_match, ci_type, page, per_page, uuid)
      context = search_data_hash[:search_trash] ? 'inactive_asset_search' : 'active_asset_search'
      params[:asset_user_id] = user_id if user_id
      fq = Workspace::PermissibleQuery::AssetsGlobalSearch.build(user, search_data_hash[:workspace_id]).to_s
      params[:freshquery] = fq if fq.present?
      params[:asset_usage_type] = search_data_hash[:usage_type] if search_data_hash[:usage_type].in?(Catalog::ItemConstants::ITEM_TYPE.values)
      results = Search::V2::QueryHandler.new(build_query_hash(account_id, context, exact_match, page, per_page, params, inclusions)).query_results
      results
    end

    def search_assets_for_mobile(account, search_data_hash, page, per_page)
      begin
        context = 'assets_lookup_search' # context to search by name, asset tag & serial number
        associations = [:ci_type, :user, :department, :agent, :location, :group]
        exact_match = Search::Utils.exact_match?(search_data_hash[:sSearch])
        es_params = build_search_params(account.id, search_data_hash, exact_match, nil, page, per_page)
        es_params[:include_asset_tag] = true
        es_params[:include_serial_number] = true
        es_params[:freshquery] = 'deleted: false and disabled: false' # to search active assets only
        query_hash = build_query_hash(account.id, context, exact_match, page, per_page, es_params, associations)
        query_hash[:fallback] = true
        Search::V2::QueryHandler.new(query_hash).query_results
      rescue
        query = { search_term: Search::Utils.extract_term(search_data_hash[:sSearch], exact_match), associations: associations, order_by: 'created_at', order_dir: 'desc' } # using default sort attributes
        account.config_items.search_active_assets_by_name_tag_serial_number(query)
      end
    end

    def search_ci(account, ci_type, page, search_data_hash, dialog_search = false, user_id = nil, per_page = 50, associations = [])
      items = []
      begin
        associations = associations.present? ? associations : (dialog_search ? [:ci_type, :user] : [:ci_type, :user, :department, :agent, :location, :group])
        items = search_assets_from_service(account, ci_type, (page || 1), search_data_hash, user_id, (Search::Utils.exact_match?(search_data_hash[:sSearch])), associations, nil, per_page)
      rescue => e
        NewRelic::Agent.notice_error(e)
      end
      items
    end

    def build_search_params(account_id, search_data_hash, exact_match, ci_type, page, per_page, uuid = nil)
      search_term = Search::Utils.extract_term(search_data_hash[:sSearch], exact_match)
      sort_by = search_data_hash[:iSortCol_0]
      es_params = {
        search_term: search_term,
        account_id: account_id,
        request_id: uuid || UUIDTools::UUID.timestamp_create.hexdigest,
        size: per_page,
        offset: per_page * (page.to_i - 1),
        sort_by: sort_by,
        sort_direction: search_data_hash[:sSortDir_0] || 'desc', # sort_direction comes as nil from mobile. so fallback is desc
        from: per_page * (page.to_i - 1)
      }
      es_params[:display_ids] = search_data_hash[:ids_to_exclude] if search_data_hash[:ids_to_exclude].present?
      es_params[:sort_by_string] = true unless %w(impact created_at).include?(sort_by)
      es_params[:asset_ci_type_id] = ci_type.subtree_ids if ci_type
      es_params
    end

    def build_query_hash(account_id, context, exact_match, page, per_page, es_params, associations = [])
      es_models = { 'configitem' => { model: 'Cmdb::ConfigItem' } }
      es_models['configitem'][:associations] = associations if associations.present?
      return {
        account_id:   account_id,
        context:      context,
        exact_match:  exact_match,
        es_models:    es_models,
        current_page: page,
        offset:       per_page * (page.to_i - 1),
        types:        ['configitem'],
        es_params:    es_params
      }
    end
  end
  end
end
