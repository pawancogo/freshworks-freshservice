class Cmdb::Filters::CustomAssetFilter < Wf::Filter
  include VisibilityAttributesConcern

  include Cmdb::CmdbHelper
  include Asset::Cache::Filters::CustomAssetFilter
  include Asset::AssetFilter

  has_many :personalised_columns_views, -> { 
    where(filter_type_id: Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:custom_asset_filter]) 
  }, class_name: "Cmdb::Filters::AssetPersonalisedColumnsView", foreign_key: :filter_id, dependent: :delete_all

  attr_accessor :query_hash

  MODEL_NAME = "Cmdb::ConfigItem"

  def self.deleted_condition(input)
    { "condition" => "deleted", "operator" => "is", "value" => input}
  end

  def self.disabled_condition(input)
    { "condition" => "disabled", "operator" => "is", "value" => input}
  end

  def self.ci_type_id_in_condition(input=[])
    input = input.join(',') if input.is_a?(Array)
    { "condition" => "ci_type_id", "operator" => "is_in", "value" => input.to_s }
  end

  JOIN_TABLES = [ "cmdb_ci_types", "users", "itil_departments",
                  "agents", "cmdb_locations", "cmdb_ci_level_0_fields",
                  "cmdb_ci_level_1_fields", "cmdb_ci_level_2_fields",
                  "cmdb_ci_level_3_fields", "cmdb_ci_level_4_fields",
                  'workspaces'
                ]

  USER_FIELDS_MAPPING = { 'author_id': 'author_type', 'last_updated_source_id': 'last_updated_source' }

  after_create :create_accessible
  after_update :save_accessible

  after_commit :clear_cache_on_create_and_delete, on: [:create, :destroy]
  after_commit :clear_cache, on: :update

  def create_accessible
    accessibles << Admin::UserAccess.new(permitted_visibility_attributes) if visibility.present?
    save
  end

  def save_accessible
    return if visibility.blank?

    accessible.update(permitted_visibility_attributes)
  end

  def has_permission?(user)
    (accessible.all_agents?) or (accessible.only_me? and accessible.user_id == user.id)
  end

  def definition
     @definition ||= begin
      defs = {}
      #default fields
      default_column_containers = Cmdb::CmdbHelper.default_columns_container_by_token
      default_column_containers.each do |token, cont|
        defs[token.to_sym] = { :container => cont }.merge( Hash[*get_all_operators_for(cont).map{|op| [op, cont] }.flatten] )
      end
      defs
    end
  end

  def default_order
    'created_at'
  end

  def default_filter(filter_name)
     default_value = 'all_assets'
     self.name = filter_name.blank? ? default_value : filter_name
     filter = Cmdb::Filters::DefaultAssetFilter.find_by_name(filter_name)
     filter = Cmdb::Filters::DefaultAssetFilter.find_by_name(default_value) unless filter
     filter.conditions.dup
  end

  def deserialize_from_params(params)
    @conditions = []
    @match                = :all
    @trash_assets         = params[:trash]
    @key                  = params[:wf_key]         || self.id.to_s
    self.model_class_name = params[:wf_model]       if params[:wf_model]
    @per_page             = params[:wf_per_page]    || ASSETS_PER_PAGE
    @page                 = params[:page]           || 1
    @order_type           = params[:wf_order_type] || default_order_type
    @order                = params[:wf_order] || default_order
    @ci_type_id           = params[:ci_type_id]
    @filter_fields_to_select   = params[:select_fields]
    
    self.id   =  params[:wf_id].to_i            unless params[:wf_id].blank?
    self.name =  params[:filter_name].to_s.strip     unless params[:filter_name].blank?
    action_hash = []
    if !params[:data_hash].blank? 
      action_hash = params[:data_hash].clone
      action_hash = ActiveSupport::JSON.decode params[:data_hash] if !params[:data_hash].kind_of?(Array)
    end
    action_hash = default_filter(params[:filter_name])  if params[:data_hash].blank?
    action_hash = action_hash.map { |hash| hash.with_indifferent_access }

    # query_hash carries the condition json between request and response. cloning the actual filter conditions action_hash before processing it.
    self.query_hash = action_hash.clone
    construct_sub_query(action_hash)
    add_user_fields_query(action_hash)

    # defining type specific fields and adding ci_type_id and deleted conditions (populated only from background)
    if( params[:ci_type_id].present? && (ci_type = Cmdb::CiType.find_from_cache({ id: params[:ci_type_id] })) )
      unless params[:default_asset_view]
        level_fields = get_all_level_fields(ci_type).values.flatten
        level_fields.each do |lf|
          cond = "#{lf.table_name}.#{lf.column_name}".to_sym
          cont = FIELD_DOM_TYPE_TO_FILTER_CONTAINER[lf.dom_type.to_sym]
          definition[cond] = { :container => cont }.merge( Hash[*get_all_operators_for(cont).map{|op| [op, cont] }.flatten] )
          if lf.field_type == "nested_field"
            lf.nested_fields.each do |nf|
              cond = "#{nf.table_name}.#{nf.column_name}".to_sym
              definition[cond] = { :container => cont }.merge( Hash[*get_all_operators_for(cont).map{|op| [op, cont] }.flatten] )
            end
          end
        end
      end
      action_hash.push(self.class.ci_type_id_in_condition(ci_type.visible_subtree_ids)) # Adding CI Type condition
    else
      # populating roots_ref_id for filtering based on Product/Vendor/Cost, if the ci_type_id is not passed.
      root_refs_for_cf = action_hash.inject([]) do |ref_ids, filter|
        ref_ids.concat([Cmdb::CmdbConstants::CI_TYPES[:hardware], Cmdb::CmdbConstants::CI_TYPES[:software], Cmdb::CmdbConstants::CI_TYPES[:consumable]]) if ["#{Cmdb::CiLevel_0Field.table_name}.#{Cmdb::CiLevel_0Field.product_field.to_s}", "#{Cmdb::CiLevel_0Field.table_name}.#{Cmdb::CiLevel_0Field.vendor_field.to_s}"].include?(filter["condition"])
        ref_ids.concat([Cmdb::CmdbConstants::CI_TYPES[:hardware], Cmdb::CmdbConstants::CI_TYPES[:software], Cmdb::CmdbConstants::CI_TYPES[:cloud]]) if filter["condition"] == "#{Cmdb::CiLevel_0Field.table_name}.#{Cmdb::CiLevel_0Field.hw_cost_field.to_s}"
        ref_ids
      end
      action_hash.push({ "condition" => "roots_ref_id", "operator" => "is_in", "value" => root_refs_for_cf.uniq.join(',') }) unless root_refs_for_cf.empty?
    end
    
    # action_hash += [ self.class.deleted_condition(false), self.class.disabled_condition(false) ]

    # self.query_hash = action_hash # query_hash carries the condition json between request and response.
    action_hash.each do |filter|
      add_condition(filter["condition"], filter["operator"].to_sym, (filter["value"].is_a?(Proc) ? filter["value"].call : filter["value"])) unless filter["value"].nil?
    end

    return self
  end

  def sql_conditions
    @sql_conditions  ||= begin
      if errors? 
        all_sql_conditions = [" 1 = 2 "] 
      else
        all_sql_conditions = [""]
        0.upto(size - 1) do |index|
          condition = condition_at(index)
          sql_condition = condition.container.sql_condition
          
          unless sql_condition
            raise Wf::FilterException.new("Unsupported operator  for container #{condition.container.class.name}")
          end
          if all_sql_conditions[0].size > 0
            all_sql_conditions[0] << ( match.to_sym == :any ? "  OR" : " AND ")
          end
          
          all_sql_conditions[0] << sql_condition[0]
          sql_condition[1..-1].each do |c|
            all_sql_conditions << c
          end
        end
      end
      
      all_sql_conditions
    end
  end

  def serialize_to_params(merge_params = {})
    params = {}
    params[:wf_type]        = self.class.name
    params[:wf_match]       = match
    params[:wf_model]       = model_class_name
    params[:wf_order]       = order
    params[:wf_order_type]  = order_type
    params[:wf_per_page]    = per_page
    params[:ci_type_id]     = @ci_type_id
    params[:data_hash]      = self.query_hash || []
    params
  end

  def results
    @results ||= begin
      handle_empty_filter!
      construct_query_params
      model_scope = @trash_assets ? Cmdb::ConfigItem.inactive : Cmdb::ConfigItem.active
      recs = model_scope.select(@columns_selected).where(@query_condition).joins(@query_joins).order(@order_clause).includes(@tables_included).paginate(page: page, per_page: per_page)
      recs.wf_filter = self
      recs
    end
  end

  def construct_query_params
    @query_condition = sql_conditions
    @query_joins = ""
    @columns_selected = ["cmdb_config_items.id", "cmdb_config_items.name", "cmdb_config_items.ci_type_id", "cmdb_config_items.impact", "cmdb_config_items.user_id", "cmdb_config_items.department_id", "cmdb_config_items.agent_id", "cmdb_config_items.display_id", "cmdb_config_items.location_id", "cmdb_config_items.asset_tag", "cmdb_config_items.group_id",  "cmdb_config_items.end_of_life", "cmdb_config_items.author_id", "cmdb_config_items.author_type", "cmdb_config_items.last_updated_source", "cmdb_config_items.last_updated_source_id", "cmdb_config_items.created_at", "cmdb_config_items.updated_at", "cmdb_config_items.is_discovery_enabled", "cmdb_config_items.workspace_id"]
    JOIN_TABLES.each do |table_name|
      @query_joins.concat(send("#{table_name}_join", @query_joins, "INNER")) if @query_condition[0].include?(table_name)
    end
    @tables_included = []
    @filter_fields_to_select.each do |field|
      already_joined = false
      if field[:association].present?
        @tables_included << field[:association]
      elsif field[:join].present?
        already_joined=true
        @query_joins.concat(send("#{field[:join]}_join", @query_joins).to_s)
        @columns_selected << send("#{field[:column]}_select")
      end
      @order = default_order if field.dig(:field_options, :is_multi_association)
      if field[:name].present? && field[:name].eql?(@order)
        col = send("#{field[:column]}_select") rescue nil # level fields does not have _select method
        if field[:join].present? && !already_joined
          @query_joins.concat(send("#{field[:join]}_join", @query_joins).to_s)
          @columns_selected << col if col
        end
        @order_clause =
                if field[:column].present?
                  col.present? ? col.split(",").map { |part| part.split(" as ")[1] }.first : field[:column]
                else
                  field[:name]
                end
      end
    end
    @order_clause =  @order_clause ? { Arel.sql(@order_clause) => @order_type } : { 'cmdb_config_items.id' => 'desc' }
    @tables_included = @tables_included | DEFAULT_ASSOCIATIONS_LOAD
    append_condition(@sub_query)
    append_condition(@user_query)
  end

  def append_condition(condition)
    return if condition.blank?
    @query_condition[0].present? ? (@query_condition[0] << "AND #{condition}") : @query_condition[0] << condition
  end

  def construct_sub_query(action_hash)
    multi_association_fields = Cmdb::CmdbConstants::ASSET_DEFAULT_ROOT_FIELDS.select { |hsh| hsh.dig('field_options', 'is_multi_association').present? }.map { |field_hsh| field_hsh['field_name'] }
    @sub_query = ''
    action_hash.each do |action|
      next unless multi_association_fields.include?(action[:condition])
      @sub_query += ' AND ' if @sub_query.present?
      @sub_query += safe_send("#{action[:condition]}_sub_query", action[:value])
    end
    action_hash.delete_if { |action| multi_association_fields.include?(action[:condition]) }
  end

  def add_additional_query(user_fields, source_id, source, action_hash)
    @user_query.present? ? @user_query += ' AND ' : @user_query = ''
    if user_fields[source].blank?
      source_not_available(user_fields, source_id, source)
    elsif user_fields[source].present? && user_fields[source].dig('value').split(',').include?('User')
      user_source_available(user_fields, source_id, source)
    else
      no_user_source(user_fields, source_id, source)
    end
    action_hash.delete_if { |action| action['condition'] == source_id || action['condition'] == source }
  end

  def source_not_available(user_fields, source_id, source) # 'created / last updated by - source' filter is empty and 'created/ last updated by - user' filter has value
    all_sources_expect_user = all_sources_expect_user_query(user_fields, source_id, source)
    user_source = user_source_query(user_fields, source_id, source)
    if user_fields[source_id]['value'] == '-1' # 'created/ last updated by - user' filter has value as none
      @user_query += all_sources_expect_user
    else # 'created/ last updated by - user' filter has value includes none or just users
      @user_query += user_fields[source_id]['value'].split(',').include?('-1') ? "(#{user_source} or (#{all_sources_expect_user}))" : user_source
    end
  end

  def user_source_available(user_fields, source_id, source) # 'created / last updated by - source' filter has value as user or user along with other sources
    user_source = user_source_query(user_fields, source_id, source)
    sources_except_user = sources_except_user_query(user_fields, source_id, source)
    sources_count = user_fields[source]['value'].split(',').count
    source_id_count = user_fields[source_id]['value'].split(',').count
    if (sources_count > 1) && (user_fields[source_id]['value'] == '-1') # 'created / last updated by - source' filter has user along with other sources and 'created / last updated by - user' filter has value as none
      @user_query += sources_except_user
    elsif sources_count == 1 # 'created / last updated by - source' filter is user and 'created / last updtaed by - user' filter has value
      @user_query += user_source
    else # 'created / last updated by - source' filter has user along with other sources and 'created / last updated by - user' filter includes none or just users
      @user_query += ((source_id_count > 1) && (user_fields[source_id]['value'].split(',').include?('-1'))) ? "((#{sources_except_user}) OR (#{user_source}))" : user_source
    end
  end

  def no_user_source(user_fields, source_id, source) # 'created / last updated by - source' filter has value expect user
    sources_except_user = sources_except_user_query(user_fields, source_id, source)
    user_source = user_source_query(user_fields, source_id, source)
    @user_query += user_fields[source_id]['value'].split(',').include?('-1') ? sources_except_user : "((#{sources_except_user}) AND (#{user_source}))" # 'created / last updated by - user' filter includes none or just users
  end

  def add_user_fields_query(action_hash)
    return if (USER_FIELDS_MAPPING.keys.map(&:to_s) & action_hash.map { |action| action['condition'] }).blank?
    user_fields = {}
    action_hash.each { |action| user_fields[action['condition']] = action if %w(author_id author_type last_updated_source last_updated_source_id).include?action['condition'] }
    USER_FIELDS_MAPPING.each do |key, value|
      next if user_fields[key.to_s].blank?
      add_additional_query(user_fields, key.to_s, value, action_hash)
    end
    action_hash
  end

  def joins
      [""]
  end

  def current_user_view
    Cmdb::Filters::AssetPersonalisedColumnsView.where("filter_id=? AND user_id=? AND filter_type_id=?",self.id, User.current.id, Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:custom_asset_filter]).first
  end

  private

  def user_source_query(user_fields, source_id, source)
    values = user_fields[source_id]['value'].split(',').map { |v| (v == '-1') ? nil : v.to_i }

    ActiveRecord::Base.sanitize_sql_array([
      "cmdb_config_items.#{source} = ? AND cmdb_config_items.#{source_id} IN (?)",
      'User',
      values
    ])
  end

  def sources_except_user_query(user_fields, source_id, source)
    source_values = user_fields[source]['value'].gsub('User', '').split(',').reject(&:blank?)

    ActiveRecord::Base.sanitize_sql_array([
      "cmdb_config_items.#{source} IN (?)",
      source_values
    ])
  end

  def all_sources_expect_user_query(user_fields, source_id, source)
    ActiveRecord::Base.sanitize_sql_array([
      "cmdb_config_items.#{source} != ?",
      'User'
    ])
  end
end
