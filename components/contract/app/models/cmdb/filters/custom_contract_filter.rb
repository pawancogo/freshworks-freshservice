class Cmdb::Filters::CustomContractFilter < Itil::Filters::ItilFilter

  include Contract::ContractHelperMethods

  MODEL_NAME = "Cmdb::Contract"

  DEFAULT_FILTERS ={
                     :active => [{ "condition" => "cmdb_contract_renewals.status", "operator" => "is", "value" => Cmdb::Contract::STATUS_KEYS_BY_TOKEN[:active]}, { "condition" => "cmdb_contract_renewals.history_type", "operator" => "is", "value" => Cmdb::Contract::HISTORY_KEYS_BY_TOKEN[:current]}],
                     :expired => [{ "condition" => "cmdb_contract_renewals.status", "operator" => "is", "value" => Cmdb::Contract::STATUS_KEYS_BY_TOKEN[:expired]}, { "condition" => "cmdb_contract_renewals.history_type", "operator" => "is", "value" => Cmdb::Contract::HISTORY_KEYS_BY_TOKEN[:current]}],
                     :all => [{ "condition" => "cmdb_contract_renewals.history_type", "operator" => "is", "value" => Cmdb::Contract::HISTORY_KEYS_BY_TOKEN[:current]}],
                     :lease => [{"condition" => "cmdb_contract_types.contract_type_id","operator" => "is","value" => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]}],
                     :maintenance => [{"condition" => "cmdb_contract_types.contract_type_id","operator" => "is","value" => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance]}],
                     software_license: [{condition: "cmdb_contract_types.contract_type_id", operator: "is", value: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software]}.with_indifferent_access],
                     warranty: [{condition: "cmdb_contract_types.contract_type_id", operator: "is", value: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:warranty]}.with_indifferent_access],
                     :expiry_range => [{"condition" => "cmdb_contract_renewals.end_date", "operator" => "is_in_the_range", "value" => "month"}, { "condition" => "cmdb_contract_renewals.status", "operator" => "is", "value" => Cmdb::Contract::STATUS_KEYS_BY_TOKEN[:active]}, { "condition" => "cmdb_contract_renewals.history_type", "operator" => "is", "value" => Cmdb::Contract::HISTORY_KEYS_BY_TOKEN[:current]} ]
                   }

  def default_filter(filter_name, from_export = false)
     default_value = :all
     self.name = filter_name.blank? ? "#{default_value}" : "#{filter_name}"
     filter_name = filter_name.to_sym unless filter_name.blank?
     return expiry_range_condition if filter_name == :expiry_range
     DEFAULT_FILTERS.fetch(filter_name, DEFAULT_FILTERS[default_value])
  end

  def results
    @results ||= begin
      handle_empty_filter!
      recs = model_class.preload(@preload)
        .where(sql_conditions).joins(joins).joins(:renewals).order(order_clause)
        .paginate(page: page, per_page: per_page)
      recs.wf_filter = self
      recs
    end
  end
  
  def deserialize_from_params(params)
    @per_page = params[:wf_per_page] || default_per_page
    @page = params[:page] || 1
    set_order(params)
    set_preload_associations(params)
    self.name = params[:filter_name] unless params[:filter_name].blank?
    action_hash = []
    if params[:data_hash].blank?
      action_hash = default_filter(params[:filter_name], !!params[:export_fields])
    else
      action_hash = ActiveSupport::JSON.decode params[:data_hash]
      default_filter(params[:filter_name], !!params[:export_fields]).each { | options | action_hash << options }
      type = action_hash[0]['value'] if action_hash[0]['condition'] == 'contract_type'
      @contract_type = Account.current.cmdb_contract_types_from_cache.select { |c_type| c_type.contract_type_id == type.to_i }.first if type.present?
    end
    self.query_hash = action_hash
    action_hash.each do |filter|
      add_condition(filter['condition'], filter['operator'].to_sym, filter['value']) unless filter['value'].nil?
    end
    return self
  end

  def joins
    if (order.split('.')[0].eql? "cmdb_contract_renewals") || (sql_conditions[0].include?("cmdb_contract_renewals"))
      table_join = ''
      table_join << ' left join cmdb_contract_type_field_data on cmdb_contract_type_field_data.contract_renewal_id = cmdb_contract_renewals.id and cmdb_contract_type_field_data.account_id = cmdb_contract_renewals.account_id' if sql_conditions[0].include?(CUSTOM_FIELD_DATA_TABLE)
      @info = ORDER_INFO[order.to_sym]
      table_name = @info[:table_name] if @info.present?
      table_join << " inner join #{table_name} on cmdb_contracts.#{@info[:base_col]} = #{table_name}.#{@info[:join_col]} and cmdb_contracts.account_id = #{table_name}.account_id" if table_name.present?
    elsif %w(lease maintenance software_license warranty).include?(name)
      table_join = [" inner join cmdb_contract_types on cmdb_contracts.contract_type = cmdb_contract_types.contract_type_id and cmdb_contracts.account_id = cmdb_contract_types.account_id"]
    end
    table_join
  end

   def definition
     @definition ||= begin
      defs = {}
      Contract::ContractConstants::DEFAULT_COLUMNS_CONTAINER_BY_TOKEN.each do |name, cont|
        defs[name.to_sym] = { get_op_list(cont).to_sym => cont }.merge( get_all_operators_for(cont).map { |op| [op, cont] }.to_h )
      end
      unless @contract_type.nil? # @contract_type is initialized in deserialize_from_params
        fields = get_all_custom_fields(@contract_type)
        fields.each do |lf|
          cond = "#{CUSTOM_FIELD_DATA_TABLE}.#{lf.column_name}".to_sym
          cont = FIELD_DOM_TYPE_TO_FILTER_CONTAINER[lf.dom_type.to_sym]
          defs[cond] = get_all_operators_for(cont).map { |op| [op, cont] }.to_h
        end
      end
      defs
    end
  end

  def set_order(params)
    @params = params
    @order_type = params[:order_type] || default_order_type
    @order = params[:order] || default_order
  end

  def set_preload_associations(params)
    if params[:format].eql?('json')
      # remove product from eager loading during products deprecation.
      @preload = [:vendor, :attachments, :product, :config_items, :type, current_data: [:requester, :approver, :renewal_items, flexifield: :custom_form]]
    else
      @preload = [:vendor, :current_data, :current_renewal]
    end

    @preload << :workspace
  end

  def get_module_name
    :contract
  end

  private

  def expiry_range_condition
    begin
      date_range = "#{Date.parse(@params[:start_date]).strftime("%d %B %Y")} - #{Date.parse(@params[:end_date]).strftime("%d %B %Y")}"
    rescue => e
      return DEFAULT_FILTERS[:expiry_range]
    end
    filter = DEFAULT_FILTERS[:expiry_range].clone
    filter[0]["value"]=date_range
    filter
  end

  def order_clause
    @order_clause ||= begin
     order_parts = order.split('.')
     if order_parts.size > 1
       { order => order_type }
     else
       if(@params[:order] != nil && @info.present?)
         table = "#{@info[:table_name]}." if @info[:table_name].present?
         @order = @info[:order_by] if @info[:order_by].present?
       end
       { Arel.sql("#{table}#{@order}") => order_type }
     end
   end
  end
end
