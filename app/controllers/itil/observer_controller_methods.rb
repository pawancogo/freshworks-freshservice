module Itil::ObserverControllerMethods 


	def new
    @va_rule.match_type = :all
	  render(:template => "itil/observer_rules/new", :locals => {:module_type => module_type,:controller => self.params[:controller]}) 
	end

	def edit
		edit_data
		render(:template => "itil/observer_rules/edit", :locals => {:module_type => module_type,:controller => self.params[:controller]})
	end

  def clone_rule
    edit_data
    @va_rule.name = "%s #{@va_rule.name}" % t('dispatch.copy_of')
    render(:template => "itil/observer_rules/clone_rule", :locals => {:module_type => module_type,:controller => self.params[:controller]})
  end   

  def index
    @va_rules = all_scoper
    respond_to do |format|
      format.html{
        @va_rules 
       }
    end
  end

	def page_layout
    action == :index ? false : self.class::APPLICATION_LAYOUT
  end

  def create
      @va_rule.action_data = params[:action_data].blank? ? [] : (ActiveSupport::JSON.decode params[:action_data])
      @va_rule.match_type ||= 'all'
      set_nested_fields_data @va_rule.action_data if @va_rule.action_data
      set_approval_type_parameters if @va_rule.action_data && (@va_rule.change_observer_rule? || @va_rule.observer_rule?)
      set_approval_data(@va_rule.action_data) if @va_rule.rule_type == Va::Config::BUSINESS_RULE or @va_rule.rule_type == Va::Config::OBSERVER_RULE
      if @va_rule.save
        flash[:notice] = t(:'flash.general.create.success', :human_name => human_name)
        flash[:highlight] = dom_id(@va_rule)
        redirect_back_or_default redirect_url
      else
        load_config
        edit_data
        render(:template => 'itil/observer_rules/new' ,:locals => {:module_type => module_type,:controller => self.params[:controller]})
      end
    end


  def update
     @va_rule.action_data = params[:action_data].blank? ? [] : (ActiveSupport::JSON.decode params[:action_data])
     set_nested_fields_data @va_rule.action_data
     set_approval_type_parameters if @va_rule.action_data && (@va_rule.change_observer_rule? || @va_rule.observer_rule?)
     set_approval_data(@va_rule.action_data) if @va_rule.rule_type == Va::Config::BUSINESS_RULE or @va_rule.rule_type == Va::Config::OBSERVER_RULE
     if @va_rule.update(params[:va_rule])
       flash[:notice] = t(:'flash.general.update.success', :human_name => human_name)
       flash[:highlight] = dom_id(@va_rule)
       redirect_back_or_default redirect_url
     else
       load_config
       edit_data
       render(:template => 'itil/observer_rules/edit',:locals => {:module_type => module_type,:controller => self.params[:controller]})
     end
  end
	
end