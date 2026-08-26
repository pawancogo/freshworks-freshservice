# encoding: utf-8
#--
# Copyright (c) 2010 Michael Berkovich, Geni Inc
#
# Permission is hereby granted, free of charge, to any person obtaining
# a copy of this software and associated documentation files (the
# "Software"), to deal in the Software without restriction, including
# without limitation the rights to use, copy, modify, merge, publish,
# distribute, sublicense, and/or sell copies of the Software, and to
# permit persons to whom the Software is furnished to do so, subject to
# the following conditions:
#
# The above copyright notice and this permission notice shall be
# included in all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
# EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
# MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
# NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE
# LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION
# OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION
# WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
#++

class Wf::Filter < ApplicationRecord
  
  self.primary_key = :id

  include Workspace::NonArchivedScope

  JOIN_NAME_INDICATOR = '>'

  self.table_name =  :wf_filters
  serialize   :data
  after_find :set_error
  after_create :set_error
  before_save :set_data_and_type
  before_destroy :set_cache_accessible
  
  belongs_to :user
  belongs_to_account
  xss_sanitize :only => [:name], :plain_sanitizer => [:name]
  
  attr_accessor :visibility, :query_hash, :advanced_query_hash
  attr_reader :cached_accessible

  has_many :accessibles,
    :class_name => 'Admin::UserAccess',
    :as => 'accessible',
    :dependent => :destroy

  has_one :helpdesk_accessible,
    :class_name => "Helpdesk::Access",
    :as => 'accessible',
    :dependent => :destroy
 
   delegate :groups, :users, :to => :helpdesk_accessible
 
  has_many :agent_groups, through: :accessibles, foreign_key: "group_id", source: :group

  scope :only_me, lambda { |user|
    joins("JOIN admin_user_accesses acc ON acc.account_id =  wf_filters.account_id AND 
      acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'")
      .where("acc.visibility = #{Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]} AND acc.user_id = #{user.id}")
  }

  scope :visible_to_user, lambda { |user|
    return esm_visible_to_user(user)
    return non_esm_visible_to_user(user)
  }

  def validation_arr
    [:name,:account_id,:model_class_name]
  end
  
  #############################################################################
  # Basics 
  #############################################################################

  def initialize(model_class = 'Helpdesk::Ticket', opts={})
    # When model_class is a hash (from new_with_class or standard AR initialization)
    if model_class.is_a?(Hash)
      # Extract model_class_name if it exists in the hash
      model_class_name_from_hash = model_class.delete(:model_class_name)
      # Call parent's initialize with the hash (for association attributes like account_id)
      ApplicationRecord.instance_method(:initialize).bind(self).call(model_class)
      self.model_class_name = model_class_name_from_hash if model_class_name_from_hash
    else
      # Legacy will_filter pattern: model_class is a String or Class
      # Explicitly call parent's initialize with an empty hash, bypassing Ruby's argument forwarding
      ApplicationRecord.instance_method(:initialize).bind(self).call({})
      self.model_class_name = model_class.to_s
    end
  end
  
  def dup
    super.tap {|ii| ii.conditions = self.conditions.dup}
  end
  
  def set_data_and_type
    self.data = serialize_to_params
    self.type = self.class.name
    self
  end
  
  def set_error
    @errors = {}
    #deserialize_from_params(self.data)
  end
  
  #############################################################################
  # Defaults 
  #############################################################################
  def show_export_options? #partial - conditions.html.erb does not seem to be used anywhere in the app now
    Wf::Config.exporting_enabled?
  end

  def show_save_options? #partial - conditions.html.erb does not seem to be used anywhere in the app now
    Wf::Config.saving_enabled?
  end

  def match 
    @match ||= :all
  end

  def key 
    @key ||= ''
  end

  def errors 
    @errors ||= {}
  end
  
  def format
    @format ||= :html
  end

  def fields
    @fields ||= []
  end
  
  #############################################################################
  # a list of indexed fields where at least one of them has to be in a query
  # otherwise the filter may hang the database
  #############################################################################
  def required_condition_keys
    []
  end
  
  def model_class
    return nil unless model_class_name
    @model_class ||= model_class_name.constantize
  end
  
  def table_name
    model_class.table_name
  end
  
  def key=(new_key)
    @key = new_key
  end
  
  def match=(new_match)
    @match = new_match
  end
  
  #############################################################################
  # Inner Joins come in a form of 
  # [[joining_model_name, column_name], [joining_model_name, column_name]]
  #############################################################################
  def inner_joins
    []
  end
  
  def model_columns
    model_class.columns
  end

  def model_column_keys
    model_columns.collect{|col| col.name.to_sym}
  end
  
  def contains_column?(key)
    model_column_keys.index(key) != nil
  end
  
  def definition
    @definition ||= begin
      defs = {}
      model_columns.each do |col|
        defs[col.name.to_sym] = default_condition_definition_for(col.name, col.sql_type)
      end
      
      inner_joins.each do |inner_join|
        join_class = inner_join.first.to_s.camelcase.constantize
        join_class.columns.each do |col|
          defs[:"#{join_class.to_s.underscore}.#{col.name.to_sym}"] = default_condition_definition_for(col.name, col.sql_type)
        end
      end
      
      defs
    end
  end

  def container_by_sql_type(type)
    raise Wf::FilterException.new("Unsupported data type #{type}") unless Wf::Config.data_types[type]
    return Wf::Config.data_types[table_name.to_sym][type] unless Wf::Config.data_types[table_name.to_sym].nil? 
    Wf::Config.data_types[type]
  end
  
  def default_condition_definition_for(name, sql_data_type)
    type = sql_data_type.split(" ").first.split("(").first.downcase
    containers = container_by_sql_type(type)
    operators = {}
    containers.each do |c|
      raise Wf::FilterException.new("Unsupported container implementation for #{c}") unless Wf::Config.containers[c]
      container_klass = Wf::Config.containers[c].constantize
      container_klass.operators.each do |o|
        operators[o] = c
      end
    end
    
    if name == "id"
      operators[:is_filtered_by] = :filter_list 
    elsif "_id" == name[-3..-1]
      begin
        name[0..-4].camelcase.constantize
        operators[:is_filtered_by] = :filter_list 
      rescue  
      end
    end
    
    operators
  end
  
  def sorted_operators(opers)
    (Wf::Config.operator_order & opers.keys.collect{|o| o.to_s})
  end
  
  def first_sorted_operator(opers)
    sorted_operators(opers).first.to_sym
  end

  def default_order
    'id'
  end
  
  def order
    @order ||= default_order
  end
  
  def default_order_type
    'desc'
  end

  def order_type
    @order_type ||= default_order_type
  end

  def order_model #doesn't seem to be used anywhere?
    @order_model ||= begin
      order_parts = order.split('.')
      if order_parts.size > 1
        order_parts.first.camelcase
      else
        model_class_name
      end
    end  
  end

  def order_clause
    @order_clause ||= begin
      order_parts = order.split('.')
      if order_parts.size > 1
        { "#{order_parts.first.camelcase.constantize.table_name}.#{order_parts.last}" => order_type }
      else
        { "#{model_class_name.constantize.table_name}.#{order_parts.first}" => order_type }
      end
    end  
  end
  
  def reverse_order_clause
    @reverse_order_clause ||= begin
      reverse_order_type = (order_type == "asc")? "desc":"asc"
      order_parts = order.split('.')
      if order_parts.size > 1
        "#{order_parts.first.camelcase.constantize.table_name}.#{order_parts.last} #{reverse_order_type}, #{order_parts.first.camelcase.constantize.table_name}.id desc "
      else
        "#{model_class_name.constantize.table_name}.#{order_parts.first} #{reverse_order_type}, #{model_class_name.constantize.table_name}.id desc "
      end
    end  
  end


  def column_sorted?(key)
    key.to_s == order
  end

  def default_per_page
    30
  end
  
  def per_page
    @per_page ||= default_per_page
  end

  def page
    @page ||= 1
  end
  
  def default_per_page_options
    [10, 20, 30, 40, 50, 100]
  end
  
  def per_page_options
    @per_page_options ||= default_per_page_options.collect{ |n| [n.to_s, n.to_s] }
  end
  
  def match_options
    [["all", "all"], ["any", "any"]]
  end
  
  def order_type_options
    [["desc", "desc"], ["asc", "asc"]]
  end

  #############################################################################
  # Can be overloaded for custom titles
  #############################################################################
  def condition_title_for(key)
    title_parts = key.to_s.split('.')
    title = key.to_s.gsub(".", ": ").gsub("_", " ")
    title = title.split(" ").collect{|part| part.split("/").last.capitalize}.join(" ")
    
    if title_parts.size > 1
      "#{JOIN_NAME_INDICATOR} #{title}"
    else
      title  
    end
  end
  
  def condition_options
    @condition_options ||= begin
      opts = []
      definition.keys.each do |cond|
        opts << [condition_title_for(cond), cond.to_s]
      end
      opts = opts.sort_by{|opt| opt.first.gsub(JOIN_NAME_INDICATOR, 'zzz') }
      
      separated = []
      opts.each_with_index do |opt, index|
        if index > 0
          prev_opt_parts = opts[index-1].first.split(":")
          curr_opt_parts = opt.first.split(":")
          
          if (prev_opt_parts.size != curr_opt_parts.size) or (curr_opt_parts.size > 1 and (prev_opt_parts.first != curr_opt_parts.first))
            key_parts = opt.last.split('.')
            separated << ["-------------- #{curr_opt_parts.first.gsub("#{JOIN_NAME_INDICATOR} ", '')} --------------", "#{key_parts.first}.id"]
          end
        end
        separated << opt
      end
      separated
    end
  end
  
  def operator_options_for(condition_key)
    condition_key = condition_key.to_sym if condition_key.is_a?(String)
    
    opers = definition[condition_key]
    raise Wf::FilterException.new("Invalid condition #{condition_key} for filter #{self.class.name}") unless opers
    sorted_operators(opers).collect{|o| [o.to_s.gsub('_', ' '), o]}
  end
  
  # called by the list container, should be overloaded in a subclass
  def value_options_for(condition_key)
    []
  end
  
  def container_for(condition_key, operator_key)
    condition_key = condition_key.to_sym if condition_key.is_a?(String)

    opers = definition[condition_key]
    raise Wf::FilterException.new("Invalid condition #{condition_key} for filter #{self.class.name}") unless opers
    oper = opers[operator_key]
    
    # if invalid operator_key was passed, use first operator
    oper = opers[first_sorted_operator(opers)] unless oper
    oper
  end
  
  def add_condition(condition_key, operator_key, values = [])
    add_condition_at(size, condition_key, operator_key, values)
  end

  def add_condition!(condition_key, operator_key, values = [])
    add_condition(condition_key, operator_key, values)
    self
  end

  def clone_with_condition(condition_key, operator_key, values = [])
    dup.add_condition!(condition_key, operator_key, values)
  end

  def valid_operator?(condition_key, operator_key)
    condition_key = condition_key.to_sym if condition_key.is_a?(String)
    opers = definition[condition_key]
    return false unless opers
    opers[operator_key]!=nil
  end
  
  def add_condition_at(index, condition_key, operator_key, values = [])
    values = [values] unless values.instance_of?(Array)
    values = values.collect{|v| v.to_s}

    condition_key = condition_key.to_sym if condition_key.is_a?(String)
    
    unless valid_operator?(condition_key, operator_key)
      opers = definition[condition_key]
      return unless opers
      operator_key = first_sorted_operator(opers)
    end
    field_options = Hash(definition.dig(condition_key, :field_options))
    
    condition = Wf::FilterCondition.new(self, condition_key, operator_key, container_for(condition_key, operator_key), values, field_options)
    @conditions.insert(index, condition)
  end
  
  #############################################################################
  # options always go in [NAME, KEY] format
  #############################################################################
  def default_condition_key
    condition_options.first.last
  end
  
  #############################################################################
  # options always go in [NAME, KEY] format
  #############################################################################
  def default_operator_key(condition_key)
    operator_options_for(condition_key).first.last
  end
  
  def conditions=(new_conditions) 
    @conditions = new_conditions
  end
  
  def conditions
    @conditions ||= []
  end
  
  def condition_at(index)
    conditions[index]
  end
  
  def condition_by_key(key)
    conditions.each do |c|
      return c if c.key==key
    end
    nil
  end
  
  def size
    conditions.size
  end
  
  def add_default_condition_at(index)
    add_condition_at(index, default_condition_key, default_operator_key(default_condition_key))
  end
  
  def remove_condition_at(index)
    conditions.delete_at(index)
  end
  
  def remove_all
    @conditions = []
  end

  #############################################################################
  # Serialization 
  #############################################################################
  def serialize_to_params(merge_params = {})
    params = {}
    params[:wf_type]        = self.class.name
    params[:wf_match]       = match
    params[:wf_model]       = model_class_name
    params[:wf_order]       = order
    params[:wf_order_type]  = order_type
    params[:wf_per_page]    = per_page
    
    0.upto(size - 1) do |index|
      condition = condition_at(index)
      condition.serialize_to_params(params, index)
    end
    
    params.merge(merge_params)
  end
  
  def to_url_params # only used in to_s
    params = []
    serialize_to_params.each do |name, value|
      params << "#{name.to_s}=#{ERB::Util.url_encode(value)}"
    end
    params.join("&")
  end
  
  def to_s #used during initialize of the current class but it is not being called default to_s is being callled
    to_url_params
  end
  
  #############################################################################
  # allows to create a filter from params only
  #############################################################################
  def self.deserialize_from_params(params) # ask ranjith
    params[:wf_type] = self.name unless params[:wf_type]
    params[:wf_type].constantize.new(params[:wf_model]).deserialize_from_params(params)
  end
  
  def deserialize_from_params(params) #used in mobile - have to ask ranjith
    @conditions = []
    @match                = params[:wf_match]       || :all
    @key                  = params[:wf_key]         || self.id.to_s
    self.model_class_name = params[:wf_model]       if params[:wf_model]
    
    @per_page             = params[:wf_per_page]    || default_per_page
    @page                 = params[:page]           || 1
    @order_type           = params[:wf_order_type]  || default_order_type
    @order                = params[:wf_order]       || default_order
    
    self.id   =  params[:wf_id].to_i  unless params[:wf_id].blank?
    self.name =  params[:wf_name]     unless params[:wf_name].blank?
    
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
    
    i = 0
    while params["wf_c#{i}"] do
      conditon_key = params["wf_c#{i}"]
      operator_key = params["wf_o#{i}"]
      values = []
      j = 0
      while params["wf_v#{i}_#{j}"] do
        values << params["wf_v#{i}_#{j}"]
        j += 1
      end
      i += 1
      add_condition(conditon_key, operator_key.to_sym, values)
    end

    if params[:wf_submitted] == 'true'
      validate!
    end

    return self
  end
  
  #############################################################################
  # Validations 
  #############################################################################
  def errors?
   (@errors and @errors.size > 0)
  end
  
  def empty?
    size == 0
  end

  def has_condition?(key)
    condition_by_key(key) != nil
  end

  def valid_format?
    Wf::Config.default_export_formats.include?(format.to_s)
  end

  def required_conditions_met?
    return true if required_condition_keys.blank?
    sconditions = conditions.collect{|c| c.key.to_s}
    rconditions = required_condition_keys.collect{|c| c.to_s}
    not (sconditions & rconditions).empty?
  end
  
  def validate!
    @errors = {}
    0.upto(size - 1) do |index|
      condition = condition_at(index)
      err = condition.validate
      @errors[index] = err if err
    end
    
    validation_arr.each do |attr|
     @errors[attr] = "is blank" if self.send(attr.to_s).blank?
    end
    
    unless required_conditions_met?
      @errors[:filter] = "Filter must contain at least one of the following conditions: #{required_condition_keys.join(", ")}"
    end
    
    errors?
  end
  
  #############################################################################
  # SQL Conditions 
  #############################################################################
  def sql_conditions
    @sql_conditions  ||= begin

      if errors? 
        all_sql_conditions = [" 1 = 2 "] 
      else
        all_sql_conditions = [""]
        condition_at(0)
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
  
  def condition_models #used in the joins method below
    @condition_models ||= begin 
      models = [] 
      conditions.each do |condition|
        key_parts = condition.key.to_s.split('.')
        if key_parts.size > 1
          models << key_parts.first.camelcase
        else
          models << model_class_name
        end
      end
      models << order_model
      models.uniq
    end  
  end
  
  def debug_conditions(conds) # called in the below debug_sql_conditions
    all_conditions = []
    conds.each_with_index do |c, i|
      cond = ""
      if i == 0
        cond << "\"<b>#{c}</b>\""
      else  
        cond << "<br>&nbsp;&nbsp;&nbsp;<b>#{i})</b>&nbsp;"
        if c.is_a?(Array)
          cond << "["
          cond << (c.collect{|v| "\"#{v.to_s.strip}\""}.join(", "))
          cond << "]"
        elsif c.is_a?(Date)  
          cond << "\"#{c.strftime("%Y-%m-%d")}\""
        elsif c.is_a?(Time)  
          cond << "\"#{c.strftime("%Y-%m-%d %H:%M:%S")}\""
        elsif c.is_a?(Integer)  
          cond << c.to_s
        else  
          cond << "\"#{c}\""
        end
      end
      
      all_conditions << cond
    end
    all_conditions
  end

  def debug_sql_conditions # called in filter/_container.html.erb - called in will_filter lib/wf/helper_methods.rb
    debug_conditions(sql_conditions)
  end

  #############################################################################
  # Saved Filters 
  #############################################################################
  def saved_filters(include_default = true) # used in wf/filter/_conditions.html.erb- not called anywhere, also config/wf/config.yml
    @saved_filters ||= begin
      filters = []
    
      if include_default
        filters = default_filters
        if (filters.size > 0)
          filters.insert(0, ["-- Select Default Filter --", "-1"])
        end
      end

      if include_default
        conditions = ["type = ? and model_class_name = ?", self.class.name, self.model_class_name]
      else
        conditions = ["model_class_name = ?", self.model_class_name]
      end

      if Wf::Config.user_filters_enabled?
        conditions[0] << " and user_id = ? "
        if Wf::Config.current_user and Wf::Config.current_user.id
          conditions << Wf::Config.current_user.id
        else
          conditions << "0"
        end
      end

      user_filters = Wf::Filter.where(conditions)
      
      if user_filters.size > 0
        filters << ["-- Select Saved Filter --", "-2"] if include_default
        
        user_filters.each do |filter|
          filters << [filter.name, filter.id.to_s]
        end
      end
        
      filters
    end
  end
  
  #############################################################################
  # overload this method if you don't want to allow empty filters
  #############################################################################
  def default_filter_if_empty
    nil
  end
    
  def handle_empty_filter!
    return unless empty?
    return if default_filter_if_empty.nil?
    load_filter!(default_filter_if_empty)
  end
  
  def default_filters #called in the saved_filters
    []
  end

  def default_filter_conditions(key) # used in the below function load_default_filter - only return empty array?
    []
  end
  
  def load_default_filter(key) # not used - /helpdesk/tickets_controller.rb has one but it is using Helpdesk::Filters::CustomTicketFilter
    default_conditions = default_filter_conditions(key)
    return if default_conditions.nil? or default_conditions.empty?
    
    unless default_conditions.first.is_a?(Array)
      add_condition(*default_conditions)
      return
    end
    
    default_conditions.each do |default_condition|
      add_condition(*default_condition)
    end
  end
  
  def reset! #only used in the below function load_fitler!
    remove_all
    @sql_conditions = nil
    @results = nil
  end
  
  def load_filter!(key_or_id) # only used in the above function - handle_empty_filter
    reset!
    @key = key_or_id.to_s
    
    load_default_filter(key)
    return self unless empty?
    
    filter = Wf::Filter.find_by(id: key_or_id.to_i)
    raise Wf::FilterException.new("Invalid filter key #{key_or_id.to_s}") if filter.nil?
    filter
  end

  #############################################################################
  # Export Filter Data
  #############################################################################
  def export_formats # used in a partial not included anywhere /wf/exporter/index.html.erb
    formats = []
    formats << ["-- Generic Formats --", -1]
    Wf::Config.default_export_formats.each do |frmt|
      formats << [frmt, frmt]
    end
    if custom_formats.size > 0
      formats << ["-- Custom Formats --", -2]
      custom_formats.each do |frmt|
        formats << frmt
      end
    end
    formats
  end

  def custom_format? # used in controller  - controllers/wf/exporter_controller.rb does not seem to be called in the app
    custom_formats.each do |frmt|
      return true if frmt[1].to_sym == format
    end
    false
  end
  
  def custom_formats # only used by the above function export_formats
    []
  end
  
  def process_custom_format # used in controller  - controllers/wf/exporter_controller.rb does not seem to be called in the app
    ""
  end
  
  def joins
    @joins ||= begin
      required_joins = []
      return nil if inner_joins.empty?
      inner_joins.each do |inner_join|
        join_model_name = inner_join.first.to_s.camelcase
        next unless condition_models.include?(join_model_name)
        
        join_table_name = join_model_name.constantize.table_name
        join_on_field = inner_join.last.to_s
        required_joins << "INNER JOIN #{join_table_name} ON #{join_table_name}.id = #{table_name}.#{join_on_field}"
      end
      required_joins
    end 
  end
  
  def results #overriden in the filters/custom_ticket_filter
    @results ||= begin
      handle_empty_filter! 
      recs = model_class.where(sql_conditions).joins(joins).order(order_clause).paginate(page: page, per_page: per_page)
      recs.wf_filter = self
      recs
    end
  end
  
  # sums up the column for the given conditions
  def sum(column_name)
    model_class.where(sql_conditions).sum(column_name)
  end

  # returns the first accessible record
  # Used to get visibility, user_id and group_id, which is common for a filter
  def accessible
    accessibles.first
  end

  def self.esm_visible_to_user(user)
    # distinct is used to avoid duplicate filters for the same user
    # because the same filter can be accessible to the user in multiple workspaces
    ws_ids = user.user_workspaces_exclude_global(:manage_tickets).map(&:display_id)
    self.joins("JOIN admin_user_accesses acc ON acc.account_id =  wf_filters.account_id AND
      acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'
      LEFT JOIN agent_groups ON acc.group_id=agent_groups.group_id AND acc.account_id = agent_groups.account_id").includes(:accessibles).where(
      ["(acc.VISIBILITY= (?) AND acc.workspace_id IN (?)) OR (acc.VISIBILITY= (?) AND wf_filters.workspace_id IN (?)) OR acc.visibility = ? OR agent_groups.user_id = ? OR (acc.visibility = ? AND acc.user_id = ?)",
        Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents], ws_ids,
        Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], ws_ids,
        Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], user.id,
        Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user.id ])
      .select("wf_filters.*, acc.user_id").distinct
  end

  def self.non_esm_visible_to_user(user)
    joins("JOIN admin_user_accesses acc ON acc.account_id =  wf_filters.account_id AND
      acc.accessible_id = wf_filters.id AND acc.accessible_type = 'Wf::Filter'
      LEFT JOIN agent_groups ON acc.group_id = agent_groups.group_id AND acc.account_id = agent_groups.account_id").includes(:accessibles)
    .where(['acc.visibility = ? OR agent_groups.user_id = ? OR (acc.visibility = ? AND acc.user_id = ?)',
      Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], user.id, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user.id])
  end

  def multi_workspace_agents_visibility?
    visibility[:visibility] == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:multi_workspace_agents]
  end

  def retrieve_workspace_ids
    filter_hash = advanced_query_hash.present? ? advanced_query_hash['all'] : query_hash
    filter_hash.filter_map { |filter| filter['value'].to_s.split(',') if filter['condition'] == 'workspace_id' }.flatten!
  end

  def set_cache_accessible
    @cached_accessible = accessible
  end
end
