class Itil::ObserverRulesController < Admin::ObserverRulesController 

  before_action :itil_feature_or_ticket_module?, only: [:new, :edit]
  before_action :check_ui_dispatcher_observer_disabled, only: [:index]
  before_action :check_dispatcher_observer_disabled, only: [:new, :create, :update, :clone_rule, :destroy, :reorder]
  before_action :check_sb_account, only: [:new, :create, :update, :clone_rule,
                                             :destroy, :reorder, :toggle_cascade, :index]

    def scoper
      (module_type == "ticket") ? current_account.observer_rules : current_account.send("#{module_type}_observer_rules")
    end

    def redirect_url
       itil_observer_rules_path
    end

    def module_type
      params[:module_type]
    end

 #common load functions used by itil modules

    def load_common_config(main_module,support_module)
      account_agents = current_account.users.technicians.select(["id,name,email, string_uc02"])
      @agents = [[0, t('admin.observer_rules.assigned_agent')]]
      @agents.concat get_event_performer
      @agents.concat [['', t('none')]].concat(account_agents.collect { |au| [au.id, au.name] })

      @note_agents = account_agents.collect{ |au| [au.name+" <"+au.email+">", au.name]}

      @status_list = [['--', t('any_val.any_status')]] + Itil::Status.statuses_list(current_account,main_module).collect{|x| x.reverse}

      @groups = [[0, t('admin.observer_rules.assigned_group')], ['', t('none')]]
      @groups.concat current_account.groups.order(:name).collect { |g| [g.id, g.name]}
      @op_types     = ActiveSupport::JSON.encode OPERATOR_TYPES
      @op_list      = ActiveSupport::JSON.encode Va::Constants.operator_list

      @main_custom_fields =current_account.send("#{main_module}_fields").event_fields 

      module_events = category_event(send("#{main_module}_events"), main_module)
      module_filter = category_filter(send("#{main_module}_filter"), main_module)
      module_actions = category_action(send("#{main_module}_actions"), main_module)

      all_events_hash = add_itil_custom_events(module_events)
      all_filters_hash = add_itil_custom_filters(module_filter)

      all_actions_hash = 
        {
        :main_module => add_itil_custom_actions(module_actions),
        :support_module => send("#{support_module}_actions")
        }
       @all_events_defs = ActiveSupport::JSON.encode all_events_hash 
       @all_filters_defs = ActiveSupport::JSON.encode all_filters_hash
       @all_actions_defs = ActiveSupport::JSON.encode all_actions_hash
       @target_action_defs =  ActiveSupport::JSON.encode target_actions  
    end

    def activate_deactivate
       @va_rule = all_scoper.find(params[:id])
       cur_params = params[:itil_va_rule] || params[:va_rule]
       rule_active = cur_params[:active]
       @va_rule.update({:active => rule_active})
       type = rule_active == "1" ? 'activation' : 'deactivation'

       flash[:highlight] = dom_id(@va_rule)
       flash[:notice] = t("flash.general.#{type}.success", :human_name => human_name)
       redirect_to itil_observer_rules_path(:anchor => module_type+"_rules")
    end

  #ends here

    def index
    end
          
    def filter_data_hash
      {
        :performer => params[:performer_data],
        :events => params[:event_data].blank? ? [] : (ActiveSupport::JSON.decode params[:event_data]),
        :conditions => params[:filter_data].blank? ? [] : (ActiveSupport::JSON.decode params[:filter_data]),
        :target => params[:target] || module_type
      }
    end

    def edit_data
      @event_input = ActiveSupport::JSON.encode @va_rule.filter_data[:events]
      @filter_input = ActiveSupport::JSON.encode @va_rule.filter_data[:conditions]
      @action_input = ActiveSupport::JSON.encode @va_rule.action_data
      @target_input = ActiveSupport::JSON.encode (@va_rule.filter_data[:target] || module_type)
    end

  private

    def category_event events, main_module
      return events unless current_account.features_included?(:default_category)
      special_cases = [['--', t('any_val.any_value')], ['', t('none')]]
      c_field = current_account.send("#{main_module}_fields").category_field 
      category_hash = build_event_hash(c_field, special_cases)
      add_hash_at(events.index{|x| x[:name] == "status"}, category_hash, events)
    end

     def add_hash_at(index,condition_hash,add_in)
      add_in.insert(index+1 ,condition_hash) 
    end

    def build_event_hash field, special_cases
      {
          :name => (field.field_type == Helpdesk::TicketField::DEFAULT_CATEGORY) ? field.name : field.column_name,
          :value => "#{field.label} #{(field.field_type == "custom_checkbox") ? t('event.is') : t('event.updated')}",
          :field_type => field.field_type,
          :domtype => (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? "nested_field" :
                          field.dom_type,
          :choices => (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? 
                        (field.nested_choices_with_special_case special_cases) : 
                          special_cases+field.picklist_values.collect{ |c| [c.value, c.value ] },
          :type => (field.field_type == "custom_checkbox") ? 1 : 2,
          :nested_fields => itil_nested_fields(field, (field.field_type == Helpdesk::TicketField::DEFAULT_CATEGORY) ? "field_name".freeze : "column_name".freeze)
        }
    end

    def add_itil_custom_events events
      special_cases = [['--', t('any_val.any_value')], ['', t('none')]]
      unless @main_custom_fields.blank? 
        events.push({ :name => -1,
                          :value => @@line_separator
                          })
        @main_custom_fields.each do |field|
          next if field.dom_type.in?(IS_UPDATED_DOM_TYPE)
          events.push(build_event_hash(field, special_cases))
        end
      end
      events
    end

    def category_filter filters, main_module
      return filters unless current_account.features_included?(:default_category)
      special_cases = [['--', t('any_val.any_value')], ['', t('none')]]
      c_field = current_account.send("#{main_module}_fields").category_field 
      category_hash = build_filter_hash(c_field, special_cases)
      add_hash_at(filters.index{|x| x[:name] == "status"}, category_hash, filters)
    end

    def build_filter_hash field, special_case
      {
              :id => field.id,
              :name => field.name,
              :value => field.label,
              :field_type => field.field_type,
              :domtype => (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? "nested_field" : field.dom_type,
              :choices =>  (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? (field.nested_choices_with_special_case special_case) 
                                    : special_case+field.picklist_values.collect { |c| [c.value, c.value ] },
              :action => "set_custom_field",
              :operatortype => Va::Constants::CF_OPERATOR_TYPES.fetch(field.field_type, "text"),
              :nested_fields => itil_nested_fields(field,"field_name")
          }
    end

    def add_itil_custom_filters filter_hash, fields =  @main_custom_fields
      special_case = [['', t('none')]]
      unless fields.blank?
        filter_hash.push({ :name => -1,
                          :value => "---------------------"
                          })
        fields.each do |field|
          filter_hash.push(build_filter_hash(field, special_case))
        end
      end
      filter_hash
    end

    def category_action actions, main_module
      return actions unless current_account.features_included?(:default_category)
      special_case = [['', t('none')]]
      c_field = current_account.send("#{main_module}_fields").category_field 
      category_hash = build_action_hash(c_field, special_case)
      add_hash_at(actions.index{|x| x[:name] == "status"}, category_hash, actions)
    end

    def build_action_hash field, special_case
        {
             :id => field.id,
             :name => field.name,
             :field_type => field.field_type,
             :value => t('set_field_label_as', :custom_field_name => field.label),
             :domtype => (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? "nested_field" : field.dom_type,
             :choices => (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? (field.nested_choices_with_special_case special_case) 
                            : special_case+field.picklist_values.collect { |c| [c.value, c.value ] },
             :action => "set_custom_field",
             :handler => field.dom_type,
             :nested_fields => itil_nested_fields(field,"field_name"),
             :unique_action => true
          }
    end

    def add_itil_custom_actions action_hash
      special_case = [['', t('none')]]
      unless @main_custom_fields.blank?
        action_hash.push({ :name => -1,
                          :value => "---------------------"
                          })
        @main_custom_fields.each do |field|
          action_hash.push(build_action_hash(field, special_case))
        end
      end
      action_hash
    end

    def itil_nested_fields(model_field,name)
      nestedfields = { :subcategory => "", :items => "" }
      if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(model_field.field_type)
        nest_field = model_field.is_a?(Helpdesk::TicketField) ? :nested_ticket_fields : :nested_fields
        model_field.send(nest_field).each do |field|
          nestedfields[(field.level == 2) ? :subcategory : :items] = { :name => field.send(name), :label => field.label }
        end
      end
      nestedfields
    end

    def target_actions
      actions = { :ticket => [{ :name => 'ticket'.freeze ,:value => t('breadcrumb.ticket_singular') ,:privilege => true}]}
      actions[:ticket].push({ :name => 'associated_child_tickets'.freeze ,:value => t('admin.observer_rules.associated_child_tickets'),
          :privilege => true}) if current_account.features_included?(:related_tickets)
      actions.update({
         :problem => [
          { :name => 'problem'.freeze ,:value => t('breadcrumb.problem_singular') ,:privilege => current_user.privilege?(:edit_problems) || current_user.privilege?(:manage_problems)},
          { :name => 'Associated tickets'.freeze ,:value => t('admin.observer_rules.associated_tickets'),:privilege => current_user.privilege?(:manage_tickets)}],
        :change => [
          { :name => 'change'.freeze ,:value => t('breadcrumb.change_singular') ,:privilege => current_user.privilege?(:edit_changes) || current_user.privilege?(:manage_changes)},
          { :name => 'Associated problems'.freeze ,:value => t('admin.observer_rules.associated_problems') ,:privilege => current_user.privilege?(:edit_problems) || current_user.privilege?(:manage_problems)}],
        :release => [
          { :name => 'release'.freeze ,:value => t('breadcrumb.release_singular') ,:privilege => current_user.privilege?(:edit_releases) || current_user.privilege?(:manage_releases)},
          { :name => 'Associated changes'.freeze ,:value => t('admin.observer_rules.associated_changes') ,:privilege => current_user.privilege?(:edit_changes) || current_user.privilege?(:manage_changes)}]
          }) if current_account.features_included?(:itil_modules)  
      actions     
   end


    def itil_feature_or_ticket_module?
      unless (current_account.features_included?(:itil_modules) || (module_type == 'ticket'))
        render :template => "/errors/non_covered_feature", :locals => {:feature => :itil_modules}
      end
    end


end