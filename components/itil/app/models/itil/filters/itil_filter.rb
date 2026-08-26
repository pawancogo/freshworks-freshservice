class Itil::Filters::ItilFilter < Wf::Filter
  include VisibilityAttributesConcern

  include Itil::Search::ItilSearch
  include Cache::Memcache::Itil::Filters::CustomItilFilter
  include Itil::LookupMethods

   attr_accessor :query_hash, :advanced_query_hash

   DEFAULT_FILTERS_FOR_SEARCH = { 
      :deleted =>  "deleted:true",
      :not_deleted => "deleted:false"
  }

  GLOBAL_WORKSPACE_DISPLAY_ID = '1'

  WLM_ORDERING_FIELDS = %w(planned_start_date planned_end_date).freeze

   has_many :dashboard_widgets, -> { 
    where(module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[get_module_name])
   }, class_name: 'Dashboard::Widget', foreign_key: 'filter_id'

   after_create :create_accessible
   after_update :save_accessible
   after_commit :clear_cache_on_create_and_delete, on: [:create, :destroy]
   after_commit :clear_cache, on: :update

   after_commit :update_dashboard, on: :update, if: -> {Account.current.custom_dashboard_enabled? && access_restricted?}

   before_destroy :update_dashboard, if: -> {Account.current.custom_dashboard_enabled?} 

  def create_accessible
    accessibles << Admin::UserAccess.new( {account_id: account_id }.merge(permitted_visibility_attributes) ) if visibility.present?
    save
  end

  def save_accessible
    @updated_accessible = accessible
    return if visibility.blank?

    @updated_accessible.update(permitted_visibility_attributes)
  end

   def has_permission?(user)
     (accessible.all_agents?) or (accessible.only_me? and accessible.user_id == user.id) or (accessible.group_agents? and !user.agent_groups.find_by(group_id: accessible.group_id).nil?) or (accessible.workspace_agents? && priv_present_in_workspace?(user))
   end

    def priv_present_in_workspace?(user)
      user.user_workspaces("view_#{model_cname.pluralize}".to_sym).map(&:display_id).include?(workspace_id)
    end

   def default_order
     'created_at'
   end

   def definition
     @definition ||= begin
      defs = {}
      mod = self.model_class_name.split("::")[1].downcase
      #default fields
      "#{self.model_class_name}Constants::DEFAULT_COLUMNS_FILTER_KEYS_BY_TOKEN".constantize.each do |name,cont|
        defs[name.to_sym] = { get_op_list(cont).to_sym => cont, name: name, container: cont, operator: get_op_list(cont) }
      end

      #Custome fields
      Account.current.send("custom_#{mod}_dropdown_fields_from_cache").each do |col|
        defs[get_id_from_field(col, mod).to_sym] = {get_op_from_field(col).to_sym => get_container_from_field(col) ,:name => col.label, :container => get_container_from_field(col), :operator => get_op_from_field(col), :options => get_custom_choices(col) }
      end 

      nested_fields = []
      nested_fields << Account.current.send("#{mod}_fields").category_field if Account.current.features_included?(:default_category)
      nested_fields.concat(Account.current.send("#{mod}_nested_fields_from_cache"))

      nested_fields.each do |col|
        defs[get_id_from_field(col, mod).to_sym] = {get_op_from_field(col).to_sym => get_container_from_field(col) ,:name => col.label, :container => get_container_from_field(col), :operator => get_op_from_field(col), :options => get_custom_choices(col) }
        col.nested_fields.each do |nested_col|
          defs[get_id_from_field(nested_col, mod).to_sym] = {get_op_list('dropdown').to_sym => 'dropdown' ,:name => nested_col.label , :container => 'dropdown', :operator => get_op_list('dropdown'), :options => [] }
        end
      end
      Account.current.memoized_change_lookup_fields.values.each do |col|
        defs[get_id_from_field(col, mod).to_sym] = {get_op_from_field(col).to_sym => get_container_from_field(col), :name => col.label, :container => get_container_from_field(col), :operator => get_op_from_field(col), :options => get_default_choices((col.field_type).to_sym, mod, "#{model_class_name}Constants")}
      end

      Account.current.send("custom_#{mod}_date_fields_from_cache").each do |col|
        defs[get_id_from_field(col, mod).to_sym] = {get_op_from_field(col).to_sym => get_container_from_field(col) ,:name => col.label, :container => get_container_from_field(col), :operator => get_op_from_field(col), :options => get_default_choices((col.field_type).to_sym,mod,"#{self.model_class_name}Constants")}
      end 

      ##### Some hack for default values
      # watcher filter support added for custom filter use case in legacy
      defs['itil_watchers.user_id'.to_sym] = ({ operator: :is_in, is_in: :dropdown, options: [], name: 'itil_watchers.user_id', container: :dropdown })
      defs[:trashed] = ({ operator: :is, is: :boolean, options: [], name: :trashed, container: :boolean})
      defs[:deleted] = ({:operator => :is,:is => :boolean, :options => [], :name => :deleted, :container => :boolean})
      defs[:requester_id] = ({:operator => :is_in,:is_in => :dropdown, :options => [], :name => :requester_id, :container => :dropdown})
      defs
    end
  end

  def results_paginate(recs)
    @using_pagy ? recs : recs.paginate(page: page, per_page: per_page)
  end

   def deserialize_from_params(params)
     @conditions = []
     @match                = :and
     @key                  = params[:wf_key]         || self.id.to_s
     self.model_class_name = params[:wf_model]       if params[:wf_model]

     @per_page             = params[:wf_per_page]    || default_per_page
     @page                 = params[:page]           || 1
     set_order(params)
     self.id   =  params[:wf_id].to_i      unless params[:wf_id].blank?
     self.name =  params[:filter_name]     unless params[:filter_name].blank?
     @group_by = params[:group_by]
     @raw_query = params[:raw_query]

     @using_pagy = params[:pagy] || false

     @fields = []
     unless params[:wf_export_fields].blank?

       params[:wf_export_fields].split(",").each do |fld|
         @fields << fld.to_sym
       end
     end

     if params[:wf_export_format].blank?
       @format = :html
     else
       @format = params[:wf_export_format].to_sym
     end

     action_hash = []
     action_hash = if params[:advanced_data_hash].present? && filters_v2?
      set_adv_action_hash(action_hash, params)
     else
      set_basic_action_hash(action_hash, params)
     end

     mod_name = get_module_name
     action_hash.each do |filter|
      filter_value = (filter['condition'].include?("itil_#{mod_name}_additional_data") && filter['datasource'].present?) ? filter['value']&.map { |val| val['id'] } : filter['value'] if filter['condition']
      filter['condition'] = :'cmdb_requests.item_id' if filter['condition']&.eql?('service_id')
      add_condition(filter["condition"], filter["operator"].to_sym, filter_value) unless filter_value.nil?
     end
     
     if params[:wf_submitted] == 'true'
       validate!
     end

     return self
   end

   def sql_conditions
     @sql_conditions  ||= begin

       if errors?
         all_sql_conditions = [" 1 = 2 "]
       else
         all_sql_conditions = [""]
         condition_at(0)
         0.upto(size - 1) do |index|
           condition = condition_at(index)
           handle_special_values(condition)
           if condition.key.to_s.include?('workspace_id')
            val = condition.container.value
            val = User.current.user_workspaces("view_#{model_cname.pluralize}".to_sym).map(&:display_id).join(',') if val.eql?(GLOBAL_WORKSPACE_DISPLAY_ID)
            condition.container.values[0] = val
           end
           sql_condition = condition.container.sql_condition

          handle_status_condition_values(condition) if unresolved_status_filter?(condition)
          handle_ci_condition_values(condition) if condition.key.to_s.include?('cmdb_requests.item_id')
          handle_monitored_by_values(condition) if condition.key.to_s.include?('itil_watchers.user_id')

          sql_condition = condition.container.sql_condition
          sql_condition[1] = condition.container.values if condition.key.to_s.include?("itil_#{get_module_name}_additional_data") && condition.key.to_s.include?('lf_bigint_')
           unless sql_condition
             raise Wf::FilterException.new("Unsupported operator  for container #{condition.container.class.name}")
           end
           if all_sql_conditions[0].size > 0 #Nil check to avoid defining container for owner_id
             all_sql_conditions[0] << ( (match.to_sym == :any || (condition.container.values.include?("-2") && condition.container.class.name.split("::").last == "Nil") ) ? "  OR" : " AND ")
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

  def handle_special_values(condition)
    type = condition.key.to_s
    return if %w(owner_id group_id status).exclude?(type) || non_pcr_module_status?(type)
    values = condition.container.value.split(','.freeze)
    if values.include?('0'.freeze)
      values.delete('0'.freeze)
      values << convert_special_values(type.to_sym)
    end
    condition.container.values[0] = values.join(','.freeze)
  end

  def non_pcr_module_status?(type)
    type.eql?('status') && %i(problem change release).exclude?(get_module_name)
  end

  def convert_special_values(type)
    case type
    when :owner_id
      User.current.id.to_s
    when :group_id
      ids = User.current.agent_groups.pluck(:group_id)
      ids.presence || ['-2'.freeze]
    when :status
      Itil::Status::unresolved_statuses(Account.current, get_module_name.to_s)
    end
  end

  def get_joins(all_conditions)
    all_joins = [""]
    condition = get_module_name
    all_joins = joins if all_conditions[0].include?("itil_#{condition}_cust_fields") || (@group_by && @group_by.include?("itil_#{condition}_cust_fields"))
    all_joins[0].concat(additional_data_joins) if all_conditions[0].include?("itil_#{condition}_additional_data") || (@group_by && @group_by.include?("itil_#{condition}_additional_data"))
    all_joins[0].concat(monitor_ships_join) if all_conditions[0].include?('itil_watchers.user_id')
    all_joins
  end

   def serialize_to_params(merge_params = {})
     params = {}
     params[:wf_type]        = self.class.name
     params[:wf_match]       = match
     params[:wf_model]       = model_class_name
     params[:wf_order]       = order
     params[:wf_order_type]  = order_type
     params[:wf_per_page]    = per_page


     params[:data_hash] = self.query_hash
     params[:advanced_data_hash] = advanced_query_hash if filters_v2?
     params

   end

   def count_without_query
     per_page.to_f*page.to_f+1
   end

  def self.create_at_condition(input)
    { "condition" => "created_at", "operator" => "is_greater_than", "value" => input}
  end

  def self.deleted_condition(input)
    { "condition" => "deleted", "operator" => "is", "value" => input}
  end

  def self.trashed_condition(input)
    { 'condition' => 'trashed', 'operator' => 'is', 'value' => input}
  end

  def self.ws_filter_condition
    {'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => GLOBAL_WORKSPACE_DISPLAY_ID }
  end

  def self.watcher_condition
    { 'condition' => 'itil_watchers.user_id', 'operator' => 'is_in', 'value' => '0' }
  end

  protected 

  def set_order(params)
    sort_fields = "#{model_class_name.demodulize}::Filter".constantize.sort_field_options.map { |x| x[1].to_s }
    sort_fields |= %w( planned_start_date planned_end_date ) if Account.current.workload_management_enabled?
    @order_type           = "#{model_class_name.demodulize}::Filter::SORT_ORDER_FIELDS".constantize.map{|x| x[0].to_s }.include?(params[:wf_order_type]) ? params[:wf_order_type] : default_order_type
    @order                = sort_fields.include?(params[:wf_order]) ? params[:wf_order] : default_order
  end

  def access_restricted?
    accessible_record = @updated_accessible || accessible
    return unless accessible_record.model_changes.key?(:visibility) ||
      accessible_record.model_changes.key?(:group_id)

    if accessible_record.only_me?
      @access_changes = { restricted_to_user_id: User.current.id }
      return true
    end

    return unless accessible_record.group_agents?

    @access_changes = { restricted_to_group_id: accessible_record.group_id }
    true
  end


  def update_dashboard
    model_klass = get_module_name
    SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {access_changes: @access_changes, filter_id: id,
    module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[model_klass]})
  end

  def created_months_ago(months=1)
    "created_at:>'#{Time.zone.now.ago(months.month).beginning_of_day.utc.iso8601}' AND created_at:<'#{Time.zone.now.utc.iso8601}'"
  end

  private

  def handle_ci_condition_values(condition)
    values = condition.container.value.split(',')
    values = Account.current.config_items.active.where(display_id: values).ids
    condition.container.values[0] = values.join(',')
  end

  def handle_monitored_by_values(condition)
    condition.container.values[0] = User.current.id.to_s
  end

  def handle_status_condition_values(condition)
    if model_cname == 'ittask'
      status_ids = Task::Status::TASKABLE_MODULES.each_with_object([]) do |mod, status_ids|
                      status_ids.concat(Task::Status.fetch_unresolved_status_ids(mod))
                    end
      condition.container.values[0] = status_ids.uniq.join(',')
    else
      condition.container.values[0] = Itil::Status.unresolved_statuses(Account.current, model_cname).join(',')
    end
  end

  def unresolved_status_filter?(condition)
    Account.current.workload_management_enabled? && condition.key.to_s.eql?('status') && condition.container.value.split(',').include?(Itil::ApiItilConstants::UNRESOLVED_STATUS_FILTER)
  end

  def model_cname
    model_class_name.split("::").last.downcase
  end

  # Overrided in module models
  def filters_v2?
    false
  end

  def set_adv_action_hash(action_hash, params)
    params[:advanced_data_hash][:all] = params[:advanced_data_hash][:all].presence || []
    params[:advanced_data_hash][:all].push({ 'condition' => 'deleted', 'operator' => 'is', 'value' => false })
    action_hash = params[:advanced_data_hash][:all]
    action_hash = action_hash + params[:advanced_data_hash][:any] if params[:advanced_data_hash][:any].present?
    self.advanced_query_hash = params[:advanced_data_hash]
    action_hash
  end

  def set_basic_action_hash(action_hash, params)
    if params[:data_hash].present?
      action_hash = params[:data_hash]
      action_hash = ActiveSupport::JSON.decode params[:data_hash] if !params[:data_hash].kind_of?(Array)
    end
    action_hash.push({ "condition" => "deleted", "operator" => "is", "value" => false}) if !params[:filter_name].eql?('deleted')
    action_hash.push({ "condition" => "workspace_id", "operator" => "is", "value" => Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) if Workspace.single_workspace_mode
    action_hash = default_filter(params[:filter_name], !!params[:export_fields])  if params[:data_hash].blank?
    self.query_hash = action_hash
  end
end
