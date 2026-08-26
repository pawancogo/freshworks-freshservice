class Admin::VaRulesController < Admin::AdminController
  before_action :sanitize_params, only: [ :create, :update ]
  include ModelControllerMethods
  include Va::AutomationHelper

  # skip_before_action :check_automation_feature
  before_action :escape_html_entities_in_json, :check_enabled
  before_action :load_config, only: [:new, :edit, :clone_rule]
  before_action :set_filter_data, only: [ :create, :update ]
  before_action :hide_password_in_webhook, only: [:edit]
  # TODO-RAILS3 password moved to application.rb but need to check action_data
  # filter_parameter_logging :action_data, :password
  
  include AutomationControllerMethods
  include Helpdesk::ReorderUtility

  def activate_deactivate
    @va_rule = all_scoper.find(params[:id])
    @va_rule.update({:active => params[:va_rule][:active]})
    type = params[:va_rule][:active] == "1" ? 'activation' : 'deactivation'

    flash[:highlight] = dom_id(@va_rule)
    flash[:notice] = t("flash.general.#{type}.success", :human_name => human_name)
    redirect_to :action => 'index'
  end

  def toggle_cascade
    if feature?(:cascade_dispatchr)
      current_account.features.cascade_dispatchr.destroy
    else
      current_account.features.cascade_dispatchr.create
    end
    current_account.reload
    head :ok
  end

  protected
  
    def scoper
      current_account.va_rules
    end

    def all_scoper
      current_account.all_va_rules
    end

    def human_name
      "Dispatch'r rule"
    end

    def sanitize_params
    end

    def set_filter_data
      @va_rule.filter_data = params[:filter_data].blank? ? [] : ActiveSupport::JSON.decode(params[:filter_data])
      set_nested_fields_data @va_rule.filter_data
    end

    def edit_data
      @filter_input = ActiveSupport::JSON.encode @va_rule.filter_data
      approval_edit_data(@va_rule.action_data) if @va_rule.rule_type == Va::Config::BUSINESS_RULE or @va_rule.rule_type == Va::Config::OBSERVER_RULE
      super
    end

    def build_object #Some bug with build during new, so moved here from ModelControllerMethods
      @va_rule = params[:va_rule].nil? ? VaRule.new : scoper.build(params[:va_rule])
    end

    def load_object
      @va_rule = all_scoper.find(params[:id])
      @item = @obj = @va_rule # Destroy of model-controller-methods needs @obj and ESM common method changes
    end

    def get_event_performer
      [[-2, I18n.t('ticket_creating_agent')]]
    end

    def load_config
      super

      filter_hash = {}
      if supervisor_rules_controller?
        filter_hash = build_supervisor_filters
      else
        add_ticket_fields(filter_hash)
        add_contact_fields(filter_hash)
      end

      @filter_defs  = ActiveSupport::JSON.encode filter_hash
      @op_types     = ActiveSupport::JSON.encode OPERATOR_TYPES
      @op_list      = ActiveSupport::JSON.encode Va::Constants.operator_list
    end

    def add_ticket_fields filter_hash
      # TODO - the below code logic has been refactored in Admin::Constants::SupervisorRuleConstants, this needs to be cleaned up
      filter_hash['ticket']   = [
        { :name => -1, :value => t('click_to_select_filter') },
        { :name => "from_email", :value => t('from_email'), :domtype => "autocompelete", 
          data_url: search_autocomplete_requesters_path, operatortype: "email" },
        { :name => "to_emails", :value => t('to_email'), :domtype => "text",
          :operatortype => "email" },
        { :name => "ticlet_cc", :value => t('ticket_cc'), :domtype => "text",
          :operatortype => "email", :condition => va_rules_controller? },
        { :name => -1, :value => @@line_separator },
        { :name => "subject", :value => t('ticket.subject'), :domtype => "text",
          :operatortype => "text" },
        { :name => "description", :value => t('description'), :domtype => "text",
          :operatortype => "text", :condition => !supervisor_rules_controller? },
        { :name => "subject_or_description", :value =>  t('subject_or_description'),
          :domtype => "text", :operatortype => "text", :condition => !supervisor_rules_controller? },
        { :name => "last_interaction", :value => I18n.t('last_interaction'), :domtype => "text",
          :operatortype => "text", :condition => observer_rules_controller? },
        { name: 'priority', value: Helpdesk::TicketField.customised_labels_for_default_fields[:priority], domtype: 'dropdown',
          choices: @ticket_priorities, operatortype: 'choicelist' },
        { :name => "ticket_type", :value => t('ticket.type'), :domtype => "dropdown",
          :choices => @ticket_types,:operatortype => "choicelist" },
        { name: 'status', value: Helpdesk::TicketField.customised_labels_for_default_fields[:status], domtype: 'dropdown',
         choices: @ticket_statuses, operatortype: 'choicelist'},
         (add_category_conditions if current_account.features_included?(:default_category)),
         (add_service_catalog_cost if can_add_service_item_conditions?),
         (add_service_catalog_category if can_add_service_item_conditions?),
         (add_service_catalog_item if can_add_service_item_conditions?),
        { name: 'source', value: Helpdesk::TicketField.customised_labels_for_default_fields[:source], domtype: 'dropdown',
          choices: Helpdesk::TicketSource.active_source_choices_by_id(current_account), operatortype: 'choicelist' },
        { :name=> "created_at", :value => t('ticket.created_during.title'), :domtype => "business_hours_dropdown",
          :operatortype => "date_time", :choices => Va::Config::CREATED_DURING_NAMES_BY_KEY.sort, :business_hours_choices => business_hours_for_account,
          :condition => va_rules_controller? },
        { :name => "responder_id", :value => I18n.t('ticket.agent'), :domtype => "dropdown",
          :operatortype => "object_id", 
          :choices => (supervisor_rules_controller? ? @agents[1..-1] : @agents[2..-1]) },
        { :name => "group_id", :value => I18n.t('ticket.group'), :domtype => "dropdown",
          operatortype: "object_id", choices: @groups[1..-1] },
        { :name => "department_name", :value => (msp_enabled? ? t('company_name') : t('department_name')), 
          :domtype => "text", :operatortype => "text",
          condition: va_rules_controller? || observer_rules_controller? },
      ]

      if supervisor_rules_controller?
        filter_hash['ticket'].push *[
          { :name => -1, :value => @@line_separator },
          { :name => "contact_name", :value => t('contact_name'), :domtype => "text", 
            :operatortype => "text" },
          { :name => "department_name", :value => (msp_enabled? ? t('company_name') : t('department_name')), 
            :domtype => "text", :operatortype => "text"}
        ]
      end

      filter_hash['ticket'] = filter_hash['ticket'].select{ |filter| !filter.nil? && filter.fetch(:condition, true) }

      add_time_based_filters filter_hash['ticket']
      add_ticket_state_filters filter_hash['ticket']
      add_custom_filters filter_hash['ticket']
      add_multi_select_filters(filter_hash['ticket'])
      add_lookup_filters(filter_hash['ticket'])
    end

    def add_time_based_filters filter_hash
      if supervisor_rules_controller?
        filter_hash.push *time_based_filters
      end
    end

    def time_based_filters
      filter_arr = [
        { :name => -1, :value => @@line_separator  },
        { :name => "created_at", :value => I18n.t('ticket.created_at'), :domtype => "number",
          :operatortype => "hours" },
        { :name => "pending_since", :value => I18n.t('ticket.pending_since'), :domtype => "number",
          :operatortype => "hours" },
        { :name => "resolved_at", :value => I18n.t('ticket.resolved_at_supervisor'), :domtype => "number",
          :operatortype => "hours" },
        { :name => "closed_at", :value => I18n.t('ticket.closed_at_supervisor'), :domtype => "number",
          :operatortype => "hours" },
        { :name => "opened_at", :value => I18n.t('ticket.opened_at'), :domtype => "number",
          :operatortype => "hours" },
        { :name => "first_assigned_at", :value => I18n.t('ticket.first_assigned_at'),
          :domtype => "number", :operatortype => "hours" },
        { :name => "assigned_at", :value => I18n.t('ticket.assigned_at'), :domtype => "number",
          :operatortype => "hours" },
        { :name => "requester_responded_at", :value => I18n.t('ticket.requester_responded_at'),
          :domtype => "number", :operatortype => "hours" },
        { :name => "agent_responded_at", :value => I18n.t('ticket.agent_responded_at'),
          :domtype => "number", :operatortype => "hours" },
        { :name => "frDueBy", :value => I18n.t('ticket.first_response_due'),
          :domtype => "number", :operatortype => "hours" },
        { :name => "due_by", :value => I18n.t('ticket.due_by'), :domtype => "number",
          :operatortype => "hours" }
      ]
      add_custom_time_status_filters(filter_arr)
    end

    def add_ticket_state_filters filter_hash
      if supervisor_rules_controller? || observer_rules_controller?
        filter_hash.push *ticket_state_filters
      end
    end

    def ticket_state_filters
      # operatortype should not be named hours for a count type.. need to change
      [
        { :name => -1, :value => @@line_separator  },
        { name: "inbound_count", value: CustomTranslate.by_strategy('ticket.inbound_count'), domtype: "number",
          operatortype: "hours" },
        { :name => "outbound_count", :value => I18n.t('ticket.outbound_count'), :domtype => "number",
          :operatortype => "hours" }
      ]

    end

    def add_custom_filters filter_hash
      special_case = [['', t('none')]]
      nested_special_case = [['--', t('any_val.any_value')], ['', t('none')]]
      cf = custom_fields
      unless cf.blank?
        filter_hash.push({ :name => -1,
                           :value => @@line_separator
                           })
        cf.each do |field|
          filter_hash.push({
                                 :id => field.id,
                                 :name => field.name,
                                 :value => field.label,
                                 :field_type => field.field_type,
                                 domtype: dom_type(field),
                                 :choices =>  (field.field_type == "nested_field") ? (field.nested_choices_with_special_case nested_special_case) 
                                                      : special_case + (field.ws_picklist_values.collect { |c| [c.value, c.value ] }),
                                 :action => "set_custom_field",
                                 :operatortype => CF_OPERATOR_TYPES.fetch(field.field_type, "text"),
                                 :nested_fields => nested_fields(field)
              })
        end
      end
    end

    def build_itil_filter_hash field, special_case
      {
        id: field.id,
        name: field.name,
        value: field.label,
        field_type: field.field_type,
        domtype: (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? "nested_field" : field.dom_type,
        choices:  (Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)) ? 
          (field.nested_choices_with_special_case special_case) : special_case+field.picklist_values.collect { |c| [c.value, c.value ] },
        action: "set_custom_field",
        operatortype: Va::Constants::CF_OPERATOR_TYPES.fetch(field.field_type, "text"),
        nested_fields: (supervisor_rules_controller? || field.is_a?(Helpdesk::TicketField)) ? nested_fields(field) : itil_nested_fields(field,"field_name")
      }
    end

    def add_contact_fields filter_hash
      filter_hash['requester'] = [
        { :name => -1, :value => t('click_to_select_filter') },
        { :name => "email", :value => t('requester_email'), :domtype => "autocompelete", 
          data_url: search_autocomplete_requesters_path, operatortype: "email" },
        { :name => "name", :value => t('requester_name'), :domtype => "text", 
          :operatortype => "text" },
        { :name => "job_title", :value => t('requester_title'), :domtype => "multiple_select", 
          :operatortype => "listArray", :place_holder => t('itil.requester_groups.job_title_select'),
          :choices => User.unique_job_titles(current_account).collect{ |title| [title, title]} },
        { :name => "time_zone", :value => t('requester_time_zone'), :domtype => "dropdown", 
          :choices => AVAILABLE_TIMEZONES, :operatortype => "choicelist",
          :condition => multi_timezone_account? },
        { :name => "language", :value => t('requester_language'), :domtype => "dropdown", 
          :choices => AVAILABLE_LOCALES, :operatortype => "choicelist",
          :condition => multi_language_account? },
        { :name => "location", :value => "Requester Location", :place_holder => t('dispatch.add_locations'),
          :domtype => "dropdown_with_cls", :operatortype => "belongs_to", :choices => Cmdb::Location.get_locations(current_account), 
          :condition => va_rules_controller?}
      ]
      add_customer_custom_fields filter_hash['requester'], "contact"
      filter_hash['requester'] = filter_hash['requester'].select{ |filter| !filter.nil? && filter.fetch(:condition, true) }
    end

    def add_customer_custom_fields filter_hash, type
      special_case = [['', t('none')]]
      cf = current_account.send("#{type}_form").send("custom_#{type}_fields")
      unless cf.blank? 
        filter_hash.push({ :name => -1,
                          :value => @@line_separator
                          })
        cf.each do |field|
          filter_hash.push({
            :id => field.id,
            :name => "#{field.name}",
            :value => field.label,
            :field_type => field.field_type,
            :domtype => field.dom_type,
            :choices => special_case+field.custom_field_choices.collect { |c| [c.value, c.value ] },
            :action => "set_custom_field",
            :operatortype => CF_CUSTOMER_TYPES.fetch(field.field_type.to_s, "text"),
            :nested_fields => nested_fields(field)
          })
        end
      end
    end

    def hide_password_in_webhook
      @va_rule.hide_password!
    end

    def business_hours_for_account
      bhrs = []
      if current_account.features_included?(:multiple_business_hours)
        account_bhs = current_account.business_calendar.map{|bc| [bc.id,bc.name]}
        bhrs = account_bhs if account_bhs.size > 1
      end
      bhrs
    end

    def add_service_catalog_category
      {:name => "requested_catalog_categories", :value => "When a service Category", :place_holder => t('dispatch.add_category_items'),
        :domtype => "multiple_select", :operatortype => "listArray", :choices => Catalog::Category.get_catalog_categories(current_account).collect { |item| item}}
    end

    def add_service_catalog_item
      {:name => "requested_catalog_items", :value => "When a service request", :place_holder => t('dispatch.add_catalog_items'),
        :domtype => "multiple_select_subconditions", :operatortype => "listArray", :choices => Catalog::Item.get_catalog_items(current_account).collect { |item| item}}
    end

    def add_service_catalog_cost
      {:name => "service_request_cost", :value => "Service Cost", :place_holder => t('catalog.item.cost'),:domtype => "number", 
        :operatortype => 'hours'}
    end

    def can_add_service_item_conditions?
      @add_service_item_conditions ||= current_account.features_included?(:service_catalog) && va_rules_controller? || observer_rules_controller?
    end

    def add_category_conditions
      field = Workspace.current.ticket_fields.category_field
      special_case = [['--', t('any_val.any_value')], ['', t('none')]]
      build_itil_filter_hash(field, special_case)
    end

    def set_approval_data(action_data)
      approval_data = action_data.detect { |f| f[:name].to_sym == :send_approval_mail }
      approval_data[:value] = approval_data[:value].split(",") unless approval_data.blank?
    end

    def approval_edit_data(action_data)
      approval_data = action_data.detect { |f| f[:name].to_sym == :send_approval_mail }
      unless approval_data.blank?
        approver_ids = Array(approval_data[:value]).map { |id| id.to_i if id.to_i > 0 }.compact
        approval_data[:init_data] = current_account.users.where(:id => approver_ids).select("id, name, #{User.last_name}, email").collect {|u| {id: u.id, name: u.name, email: u.email}} unless approver_ids.blank?
      end
    end

    def check_dispatcher_observer_disabled
      if Account.current.dispatcher_observer_disabled?
        access_denied and return   
      end
    end

    def check_ui_dispatcher_observer_disabled      
       render_404 if current_account.observer_disabled?
    end

    def check_enabled
      render_404  if cname.eql?("va_rule")
    end

  private

  def add_custom_time_status_filters(filter_arr)
    custom_statuses = Account.current.ticket_status_values_from_cache.select { |status| !status.is_default? }
    return filter_arr unless custom_statuses.present?
    custom_statuses.each do |status|
      filter_arr.push({ name: 'hours_since_custom_status', status_id: status.status_id, value: I18n.t('admin.supervisor_rule.custom_status', status_name: RailsFullSanitizer.sanitize(status.name)), domtype: :number, operatortype: :hours })
    end
    filter_arr
  end

  def allowed_permit_action?
    [:create, :update].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    [:name, :description, :match_type, :active, :rule_type, :position, :filter_data, :action_data]
  end

  def nscname
    @nscname ||= 'va_rule'
  end
end
