# encoding: utf-8
class Helpdesk::SlaPoliciesController < Admin::AdminController
  include Helpdesk::ReorderUtility
  include BusinessRules::FilterComponentHelper
  include Itil::RouteHelper

  verify_workspace_access! mod: :sla_policies
  before_action only: [:new, :create, :clone] do |c|
    c.requires_feature :customer_slas
  end
  before_action :check_sla_limit?, only: [:create, :clone]
  before_action :load_sla_policy, only: [ :update, :destroy, :activate ]
  before_action :initialize_escalation_level_details, only: [ :edit, :clone ]
  before_action :handle_sla_detail_time_units, only: [:create, :update]
  before_action :verify_sla, only: :destroy
  before_action :initialize_mod, only: [:filter_component_source_data]
  before_action :migrate_to_v2_cond, only: [:edit, :clone]
  before_action :sanitize_params, only: [:create, :update]
  before_action :permit_params, only: [:create, :update, :activate]

  SLA_META_FIELDS = %w(department_id requested_parent_catalog_item requested_parent_catalog_category responder_id department_ids requester_group_ids location_id)
  ANY = '--'
  MAX_SLA_LIMIT = 500
  SPECIAL_CHAR_SANITIZATION_FIELD_TYPE = %w(custom_dropdown default_category nested_field)

  def index
    @sla_policies = scoper
    respond_to do |format|
      format.html # index.html.erb
      format.xml  { render :xml => @sla_policies }
    end    
  end

  def new
    @sla_policy = scoper.new
    4.times { @sla_policy.sla_details.build }

    respond_to do |format|
      format.html # new.html.erb
      format.xml  { render :xml => @sla_policy }
    end
  end

  def edit
    respond_to do |format|
      format.html # edit.html.erb
      format.xml  { render :xml => @sla_policy }
    end
  end

  def create
    @sla_policy = scoper.new(params[nscname])
    params[:SlaDetails].each { |_k, sla|  @sla_policy.sla_details.build(sla) }
    @sla_policy.position = scoper.maximum(:position).to_i + 1
    if @sla_policy.save
        flash[:notice] = t(:'flash.general.create.success', :human_name => I18n.t('sla_policy.human_name'))
        flash[:highlight] = dom_id(@sla_policy)
        redirect_to :action => 'index'
    else
      flash[:notice] = t(:'flash.general.create.failure', :human_name => I18n.t('sla_policy.human_name'))
      render :action => 'new'
    end
  end

  def update
    params[nscname][:sla_details_attributes] = params[:SlaDetails].values
    if @sla_policy.update(params[nscname])
      if request.xhr?
        render :json => {status: true}
      else
        respond_to do |format|
          format.html { 
          flash[:highlight] = dom_id(@sla_policy)
          flash[:notice] = t(:'flash.general.update.success', :human_name => I18n.t('sla_policy.human_name'))
          redirect_to :action => 'index'}
          format.xml  { head :ok }
        end
      end
    else
      if request.xhr?
        render :json => {status: false}
      else
        respond_to do |format|
          format.html { render :action => "edit" }
          format.xml  { render :xml => @sla_policy.errors, :status => :unprocessable_entity }
        end
      end
    end
  end

  def destroy
    @sla_policy.soft_delete
    respond_to do |format|
      format.html { 
        flash[:notice] = t(:'flash.general.destroy.success', :human_name => I18n.t('sla_policy.human_name'))
        redirect_to(resource_locator('sla_policies', :index)) }
      format.xml  { head :ok }
    end
    
  end

  def activate
    if @sla_policy.can_be_activated? && 
        @sla_policy.update({:active => params[nscname][:active]})
      
      type = params[nscname][:active] == "1" ? 'activation' : 'deactivation'
      
      flash[:highlight] = dom_id(@sla_policy)
      flash[:notice] = t("flash.general.#{type}.success", :human_name => I18n.t('sla_policy.human_name'))
      redirect_to :action => 'index'
      # format.json {render :json => {:head => :ok}}
    else
      flash[:notice] = t(:'flash.general.activation.failure', :human_name => I18n.t('sla_policy.human_name'))
      redirect_to :action => 'index'
      # format.json {render :json => {:status => :unprocessable_entity}}
    end
  end

  def clone
    @sla_policy.name = "#{t('dispatch.copy_of')} #{@sla_policy.name}"
    @sla_policy.is_default = false
    respond_to do |format|
      format.html
    end
  end

  def reorder
    compare_and_reorder
  end
  
  protected

  def initialize_mod
    @modules = params[:modules]
    add_msp_modules(@modules)
    @label_hash = {}
    @modules.each do |mod|
      @label_hash[mod] = CustomTranslate.by_strategy("itil.field_template.#{mod}_fields")
    end
    @v1_api = true
    @sub_cond = true
    @top_level_catalog_choices = current_account.service_catalog_enabled?
  end

  # Override FilterComponentHelper begin

  def fetch_meta_fields
    fields = SLA_META_FIELDS | BusinessRules::Constants::LOOKUP_FIELDS
    Account.current.msp? ? fields | MSP_SUPPORTED_META_FIELDS : fields
  end

  # Override FilterComponentHelper end

  def sanitize_params
    params[nscname][:name] = CGI.unescapeHTML(RailsFullSanitizer.sanitize(params[nscname][:name]))
    params[nscname][:description] = CGI.unescapeHTML(RailsFullSanitizer.sanitize(params[nscname][:description]))
    return params unless params.dig(nscname, :conditions).present?
    cond_data = JSON.parse(params[nscname][:conditions])
    cond_data.each do |_match_type, conditions|
      conditions.each do |condition|
        condition['value'] = CGI.unescapeHTML(RailsFullSanitizer.sanitize(condition['value'])) if condition.dig('value').present? && condition.dig('value').is_a?(String) && !condition.dig('field_type').in?(SPECIAL_CHAR_SANITIZATION_FIELD_TYPE)
      end
    end
    params[nscname][:conditions] = cond_data
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def migrate_to_v2_cond
    if @sla_policy.conditions.present? && !@sla_policy.cond_v2?
      Rails.logger.info("SLA old_cond migrate_to_v2_cond- #{@sla_policy.conditions}, acc_id-#{Account.current.id}")
      match_conditions = []
      sla_v1_conditions = @sla_policy.conditions
      sla_v1_conditions.each do |cond_key, cond_val|
        case cond_key
          when 'department_id', 'group_id', 'source'
            match_conditions << { name: cond_key, evaluate_on: 'ticket', operator: 'includes', value: cond_val }
         when 'ticket_type'
              parent_cond = { name: 'ticket_type', evaluate_on: 'ticket', operator: 'includes', value: cond_val }
              subconditions_arr = []
              if sla_v1_conditions.key?('requested_parent_catalog_item')
               subconditions_arr << { name: 'requested_parent_catalog_item', evaluate_on: 'ticket', operator: 'includes', value: sla_v1_conditions['requested_parent_catalog_item']['ids'], parent_name: "service_request" }
              end
              if sla_v1_conditions.key?('requested_parent_catalog_category')
                subconditions_arr << { name: 'requested_parent_catalog_category', evaluate_on: 'ticket', operator: 'includes', value: sla_v1_conditions['requested_parent_catalog_category'], parent_name: "service_request" }
              end
              if subconditions_arr.present?
                parent_cond['subcondition_data'] = {}
                parent_cond['subcondition_data']['any'] = subconditions_arr
              end
              match_conditions << parent_cond
          when 'category'
            unless cond_val[:value].empty?
              if cond_val[:value].eql?(ANY)
                match_conditions << { name: 'category', evaluate_on: 'ticket', operator: 'is_any_value' }
              else
                match_conditions << { name: 'category', evaluate_on: 'ticket', operator: 'includes', value: cond_val[:value] }
              end
            end
            cond_val[:nested_rules].each do |nest_cond|
              next if nest_cond['value'].empty?
              if nest_cond['value'].eql?(ANY)
                match_conditions << { name: nest_cond[:name], evaluate_on: 'ticket', operator: 'is_any_value' }
              else
                match_conditions << { name: nest_cond[:name], evaluate_on: 'ticket', operator: 'includes', value: nest_cond[:value] }
              end
            end
          # v1 cond format- {"group_id"=>[1, 2], "source"=>[1], "ticket_type"=>["Incident", "Service Request"], "requested_parent_catalog_item"=>{"ids"=>[229, 230]}, "requested_parent_catalog_category"=>[1, 3], "category"=>{"value"=>"Software", "nested_rules"=>[{"name"=>"sub_category", "value"=>"Windows"}, {"name"=>"item_category", "value"=>""}]}, "department_id"=>[4, 1]}
          # v2 cond format- {"all"=>[{"name"=>"group_id", "operator"=>"includes", "value"=>["1", "2"], "evaluate_on"=>"ticket"}, {"name"=>"source", "operator"=>"includes", "value"=>["1"], "evaluate_on"=>"ticket"}, {"name"=>"ticket_type", "operator"=>"includes", "value"=>["Incident", "Service Request"], "field_type"=>"custom_operator_list", "subcondition_data"=>{"any"=>[{"name"=>"requested_parent_catalog_item", "parent_name"=>"service_request", "operator"=>"includes", "value"=>["229", "230"], "evaluate_on"=>"ticket"}, {"name"=>"requested_parent_catalog_category", "parent_name"=>"service_request", "operator"=>"includes", "value"=>["1", "3"], "evaluate_on"=>"ticket"}]}, "evaluate_on"=>"ticket"}, {"name"=>"category", "operator"=>"includes", "value"=>["Software"], "evaluate_on"=>"ticket"}, {"name"=>"sub_category", "operator"=>"includes", "value"=>["Windows"], "field_type"=>"custom_dropdown", "evaluate_on"=>"ticket"}, {"name"=>"department_id", "operator"=>"includes", "value"=>["4", "1"], "evaluate_on"=>"ticket"}]}
        end
      end
      @sla_policy.conditions = { all: match_conditions }.with_indifferent_access
      # remove this logger once stable
      Rails.logger.info("SLA new_cond migrate_to_v2_cond- #{@sla_policy.conditions}, acc_id-#{Account.current.id}")
    end
    load_meta_data
  end
    # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

    def scoper
      Workspace.current.safe_send(scope_name).ticket.all_policies
    end

    def scope_name
      (action != :index) ? 'ws_sla_policies' : 'sla_policies'
    end

    def cname #possible dead code
      @cname ||= controller_name.singularize
    end

    def nscname
      @nscname ||= controller_path.gsub('/', '_').singularize
    end

    def accessible_permit_keys
      return [:active] if activate?
      [ :name, :id, :description, :is_default, :active, :position, :policy_type, :parent_entity, { datatype: [:ticket_type, :category]}, {conditions: {}}, {escalations: {}}]
    end

    # overridding this here to permit sla details
    def permit_params
      params[permit_cname] = params[permit_cname].except(*accessible_except_keys).permit(*accessible_permit_keys)
      params[:SlaDetails] = params[:SlaDetails]&.permit(Sla::PolicyConstants::SLA_DETAILS_KEYS)
    end

    def activate?
      action_name.eql?('activate')
    end

    def reorder_scoper
      scoper.active
    end
    
    def reorder_redirect_url
      resource_locator('sla_policies', :index)
    end

    def load_sla_policy
      @item = @sla_policy = scoper.find(params[:id])
      # @item used inside FilterComponentHelper
    end

    def initialize_escalation_level_details
      @item = @sla_policy = scoper.includes(:sla_details).find(params[:id])
      # @item used inside FilterComponentHelper
      unless (@sla_policy.is_default || @sla_policy.conditions[:department_id].blank?)
        @departments = current_account.departments.select("id, name").where(id: @sla_policy.conditions[:department_id]).map {|department|
          [department.name, department.id]
        }
      end
      return if @sla_policy.escalations.blank?

      fetch_time_and_agents_list
      fetch_agents
    end

    def verify_sla
      access_denied if @sla_policy.is_default
    end

    def fetch_time_and_agents_list
      @agents_id = []
      @esc_agents = {}
      @esc_ag_list = {}
      @agent_data = {}
      @time = {}
      Helpdesk::SlaPolicy::ESCALATION_TYPES.each do |escalation_type|
        next if @sla_policy.escalations[escalation_type].blank?
        @sla_policy.escalations[escalation_type].each_pair do |level, escalation_details|
          key = "#{escalation_type}_#{level}"
          @time[key] = escalation_details[:time]
          @esc_agents[key] = escalation_details[:agents_id] if escalation_details[:agents_id].present?
          @esc_ag_list[key] = escalation_details[:ag_list] if escalation_details[:ag_list].present?
          @agent_data[key] = {}
          if(@esc_agents[key])
            @agent_data[key][:agent_info] = current_account.users.where(id: @esc_agents[key]).select("id, name, #{User.last_name}, email").collect { |u| { id: u.id, name: u.name, email: u.email } }
          end
          if(@esc_ag_list[key])
            @agent_data[key][:ag_list_info] = current_account.groups_from_cache.select { |group| @esc_ag_list[key].include? group["id"] }.map { |u| { id: u.id, name: CGI.unescapeHTML(u.name) } }
          end
        end
      end
    end

    def fetch_agents
      unless @agents_id.blank? 
        @agents_cache = {}
        @agents_id.uniq!
        current_account.users.technicians.visible.where(id: @agents_id).select("id, name, email").each{|agent| 
          @agents_cache[agent.id] = {:name => agent.name, :email => agent.email}
        }
      end
    end

    def handle_sla_detail_time_units
      (0..3).each do |key| # 0 to 3 key used identify each sladetail.
        key = key.to_s
        # params select will hold units in seconds.
        time_unit_details = params_hash(params[:select][key]).each_with_object({}) { |(time, unit), new_hash| new_hash["#{time}_unit"] = Helpdesk::SlaDetail::TIME_UNITS_BY_SECONDS[unit.to_i]  }
        # merge it to sladetail params.
        params[:SlaDetails][key].merge!(time_unit_details)
      end
    end

    def filter_comp_fields
      Workspace.current.active_ticket_fields_from_cache.reject { |field| field.name.in?(BLACKLISTED_CONDITIONS) }
    end

    def check_sla_limit?
      # sla limit checks for special account
      sla_limit_key = Itil::RedisKeys::SLA_LIMIT % {account_id: current_account.id}
      sla_limit = $redis_others.get(sla_limit_key)&.to_i
      return if Workspace.current.sla_policies.ticket.all_policies.count <= (sla_limit || MAX_SLA_LIMIT) # Both Global and local sla policies is considered here
      flash[:notice] = t(:'maximum_limit_msg', mod: I18n.t('sla_policy.human_name'))
      redirect_to action: 'index'
    end
end
