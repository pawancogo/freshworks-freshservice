class Itil::VaRulesController < Admin::VaRulesController
  before_action :load_data, only: [:create, :update]
  before_action :check_workflow_feature
  before_action :check_ui_dispatcher_observer_disabled, only: [:index]
  before_action :check_dispatcher_observer_disabled, only: [:new, :create, :update, :clone_rule,
      :destroy, :reorder, :toggle_cascade]
  before_action :check_sb_account, only: [:new, :create, :update, :clone_rule,
                                                               :destroy, :reorder, :toggle_cascade, :index]

  def index
    @va_rules = all_scoper if module_type
    @va_rules
  end

  def new
    @va_rule.match_type = :all
    render(:template => "itil/va_rules/new", :locals => {:module_type => module_type,
                                                         :controller => self.params[:controller]})
  end

  def edit
    edit_data
    render(:template => "itil/va_rules/edit", :locals => {:module_type => module_type,
                                                          :controller => params[:controller]})
  end

  def create
    @va_rule.match_type ||= 'all'
    if @va_rule.save
      flash[:notice] = t(:'flash.general.create.success', :human_name => human_name)
      flash[:highlight] = dom_id(@va_rule)
      redirect_back_or_default redirect_url
    else
      handle_error
      render(:template => 'itil/va_rules/new' ,:locals => {:module_type => module_type,
                                                           :controller => self.params[:controller]})
    end
  end


  def update
    if @va_rule.update(params[:va_rule])
      flash[:notice] = t(:'flash.general.update.success', :human_name => human_name)
      flash[:highlight] = dom_id(@va_rule)
      redirect_back_or_default redirect_url
    else
      handle_error
      render(:template => 'itil/va_rules/edit',:locals => {:module_type => module_type,
                                                           :controller => self.params[:controller]})
    end
  end


  def clone_rule
    edit_data
    @va_rule.name = "#{t('dispatch.copy_of')} #{@va_rule.name}"
    render(:template => "itil/va_rules/clone_rule", :locals => {:module_type => module_type,
                                                                :controller => params[:controller]})
  end

  def activate_deactivate
     @va_rule = all_scoper.find(params[:id])
     rule_active = (params[:itil_va_rule] || params[:va_rule])[:active]
     @va_rule.update({:active => rule_active})
     type = rule_active == "1" ? 'activation' : 'deactivation'
     flash[:highlight] = dom_id(@va_rule)
     flash[:notice] = t("flash.general.#{type}.success", :human_name => human_name)
     redirect_to itil_va_rules_path(:anchor => "#{module_type}_rules")
  end

  def get_event_performer
   [[-2, I18n.t("#{module_type}_creating_agent")]]
  end

  def load_common_config

    account_agents = current_account.users.unblocked.technicians.select(["id, name, email, string_uc02"])
    @agents = [[0, t('admin.observer_rules.assigned_agent')]]
    @agents.concat get_event_performer
    @agents.concat [['', t('none')]].concat(account_agents.collect { |au| [au.id, au.name] })

    @note_agents = account_agents.collect{ |au| [au.name+" <"+au.email+">", au.name]}

    @status_list = [['--', t('any_val.any_status')]] + Itil::Status.statuses_list(current_account,module_type).
                                                                                          collect{|x| x.reverse}
    
    @groups = [[0, t('admin.observer_rules.assigned_group')], ['', t('none')]]
    @groups.concat Workspace.current.groups.select("id, name").order(:name).collect { |g| [g.id, g.name] }

    # module_filters = add_itil_category_filter(send("#{module_type}_filters"))
    # module_actions = add_itil_category_action(send("#{module_type}_actions"))

    filter_hash = add_itil_custom_filters(send("#{module_type}_filters"))

    action_hash = add_itil_custom_actions(send("#{module_type}_actions"))

    filter_hash = filter_hash.select{ |filter| !filter.nil? && filter.fetch(:condition, true) }

    action_hash = action_hash.select{ |action| !action.nil? && action.fetch(:condition, true) }

    @action_defs = ActiveSupport::JSON.encode action_hash
    @filter_defs = ActiveSupport::JSON.encode filter_hash
    @op_types = ActiveSupport::JSON.encode OPERATOR_TYPES
    @op_list = ActiveSupport::JSON.encode Va::Constants.operator_list
  end

  def custom_fields_list
    @custom_fields ||= current_account.send("#{module_type}_fields").custom_fields.where("field_type != 'custom_date'")
  end

  def add_itil_category_filter
    field = current_account.send("#{module_type}_fields").category_field 
    special_case = [['--', t('any_val.any_value')], ['', t('none')]]
    build_itil_filter_hash(field, special_case)
  end

  def add_itil_custom_filters(filter_hash, fields = custom_fields_list)
    special_case = [['', t('none')]]
    unless fields.blank?
      filter_hash.push({ :name => -1,:value => "---------------------"})
      fields.each do |field|
        filter_hash.push(build_itil_filter_hash(field, special_case))
      end
    end
    filter_hash
  end

  def add_itil_category_action
    special_case = [['', t('none')]]
    c_field = current_account.send("#{module_type}_fields").category_field 
    build_itil_action_hash(c_field, special_case)
  end

  def add_itil_custom_actions action_hash
    special_case = [['', t('none')]]
    unless custom_fields_list.blank?
      action_hash.push({ :name => -1,:value => "---------------------"})
      custom_fields_list.each do |field|
        action_hash.push(build_itil_action_hash(field, special_case))
      end
    end
     action_hash
  end

  def build_itil_action_hash field, special_case
    {
            :id => field.id,
            :name => field.name,
            :field_type => field.field_type,
            :value => t('set_field_label_as', :custom_field_name => field.label),
            :domtype => (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? "nested_field" : field.dom_type,
            :choices => (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? (field.
             nested_choices_with_special_case special_case) : 
             special_case+field.picklist_values.collect { |c| [c.value, c.value ] },
            :action => "set_custom_field",
            :handler => field.dom_type,
            :nested_fields => itil_nested_fields(field,"field_name"),
            :unique_action => true
        }
  end

  def itil_nested_fields(model_field,name)
    nestedfields = { :subcategory => "", :items => "" }
    if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(model_field.field_type)
      model_field.nested_fields.each do |field|
        nestedfields[(field.level == 2) ? :subcategory : :items] = { :name => field.send(name),
                                                                     :label => field.label }
      end
    end
    nestedfields
  end



  protected

  #should define module type method in respective controllers
  def scoper
    (module_type == "ticket") ? current_account.va_rules : current_account.send("#{module_type}_va_rules")
  end

  def all_scoper
    (module_type == "ticket") ? current_account.all_va_rules : current_account.
                                                                send("all_#{module_type}_va_rules")
  end

  def redirect_url
    itil_va_rules_path(:anchor => "#{module_type}_rules")
  end

  def page_layout
   action == :index ? false : APPLICATION_LAYOUT
  end

  def controller_name
    "va_rules"
  end

  def human_name
    "#{module_type.capitalize} Dispatcher Rule"
  end


  def module_type
    params[:module_type]
  end

  def load_data
    @va_rule.action_data = params[:action_data].blank? ? [] : (ActiveSupport::JSON.decode params[:action_data])
    set_nested_fields_data @va_rule.action_data if @va_rule.action_data
    set_approval_type_parameters if @va_rule.action_data
    set_approval_data(@va_rule.action_data) if @va_rule.rule_type == Va::Config::BUSINESS_RULE or @va_rule.rule_type == Va::Config::OBSERVER_RULE
  end


  def handle_error
    load_config
    edit_data
  end  

  def check_workflow_feature
    raise ActionController::RoutingError, "Not Found" if current_account.workflow_enabled?
  end

end
