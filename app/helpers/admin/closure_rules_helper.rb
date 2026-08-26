# frozen_string_literal: true
module Admin::ClosureRulesHelper

    def load_object
        @closure_rules_ticket = Config.ws_closure_rules_ticket_config(Workspace.current)
        @closure_rules_ticket ||= {}
        @closure_rules_ticket_template = closure_rules_ticket_hash
        return unless Workspace.current.itil_enabled?
        @closure_rules_problem = Config.ws_closure_rules_problem_config(Workspace.current)
        @closure_rules_problem ||= {}
        @closure_rules_problem_template = closure_rules_problem_hash
    end

    def render_as_list(name_array, render_config, config_key)
        ele_name = name_construction(name_array.dup)
        ele_dom_type = render_config.first
        ele_value = render_config.last
        config_value = instance_variable_get("@closure_rules_#{config_key}")
        checked = config_value.dig(*name_array)&.include?(ele_value)
        ele_id = name_array.join('_') + ele_value
        case ele_dom_type
            when :checkbox
                check_box_tag(ele_name, ele_value, checked, id: ele_id) + label_tag(t("closure_rules.#{ele_value}"), nil, {class: "conditions-name", for: ele_id})
            when :radiobutton
                radio_button_tag(ele_name, ele_value, checked, id: ele_id) + label_tag(t("closure_rules.#{ele_value}"), nil, {class: "conditions-name", for: ele_id})
            when :nested
                parent_dom_type = render_config[1]
                nested_elements = render_config[2]
                render_nested(ele_name, ele_value, parent_dom_type, nested_elements, name_array, config_key)
        end
    end

    def closure_rules_tab
        fields = [%w[ticket_closure Tickets]]
        problem_fields = %w[problem_closure Problems]
        fields.push(problem_fields) if Workspace.current.itil_enabled? && !User.current.business_agent?
        content_tag(:ul, class: "tabs", data: { tabs: "tabs" }) do
          safe_join(
            fields.map.with_index do |t, index|
              is_active = (index == 0) # Mark the first tab as active
              content_tag(:li, class: is_active ? "active first" : "") do
                link_to(t[1], "##{t[0]}", "data-module" => t[1], id: "#{t[0]}Tab") +
                  content_tag(:div, "", class: "active-indicator")
              end
            end
          )
        end
    end

    def closure_rules_ticket_hash
        ticket_closure_rules =   [
            [:checkbox, 'check_ticket_incompleted_tasks'],
            [:nested, :checkbox, 
            [[:radiobutton, 'check_child_tickets_closed'],
            [:radiobutton, 'check_child_tickets_closed_or_resolved']
            ],
            'check_child_tickets'
            ]
        ]

        ticket_closure_rules.unshift([:checkbox, 'check_ticket_time_tracker']) if current_account.features_included?(:timesheets)

        ticket_closure_rules_config =  { 
            closed: ticket_closure_rules,
            resolved: ticket_closure_rules
        }

        closure_rules_type = {
          ticket: workspace_type_keys.each_with_object({}) do |key, out|
              closure_rule_config = ticket_closure_rules_config.deep_dup

              # Handling major incident closure rules
              if key == :major_incident
                  closure_rule_config.each do |state, value|
                      value << [:checkbox, 'check_ticket_resolution']
                      value << [:checkbox, 'check_post_incident_report_is_published'] if state == :closed # PIR only available after major incident resolved. Hence adding only to closed state
                  end
              end

              out[key] = closure_rule_config
          end
        }.deep_freeze
        closure_rules_type
    end

    def workspace_type_keys
        public_send("#{current_account.mode}_type_keys")
    end

    def itsm_type_keys
        request_type_key = Workspace.current.request_ticket_type.value.parameterize('_').to_sym
        keys = Workspace.current.incident_enabled? ? [:incident, request_type_key] : [request_type_key]
        Workspace.current.major_incident_enabled? ? keys << :major_incident : keys
    end

    def msp_type_keys
        keys = [:incident]
        keys << :service_request if current_account.features_included?(:service_catalog)
        keys
    end

    def closure_rules_problem_hash
        problem_closure_rules = [
            [:nested, :checkbox,
             [[:radiobutton, 'check_incident_closed'],
              [:radiobutton, 'check_incident_closed_or_resolved']
             ],
             'check_incident'
            ],
            [:checkbox, 'check_problem_incompleted_tasks'],
            [:checkbox, 'check_analysis_completed'],
            [:checkbox, 'check_workaround_or_solution_added']
        ]

        problem_closure_rules.unshift([:checkbox, 'check_problem_time_tracker']) if current_account.features_included?(:timesheets)

        closure_rules_type = {
            problem: {
                closed: problem_closure_rules
            }
        }.deep_freeze
        closure_rules_type
    end

    def self.status_based_config
        base_config = %w[check_ticket_incompleted_tasks check_child_tickets_closed_or_resolved]
        { closed: base_config, resolved: base_config }
    end

    def self.mi_closure_rule_config
        status_based_config.tap { |hsh| hsh[:closed] = hsh[:closed].dup << 'check_post_incident_report_is_published' }
    end

    private

    def render_nested(ele_name, parent_label_name, parent_dom_type, nested_elements, name_array, config_key)
        config_value = instance_variable_get("@closure_rules_#{config_key}")
        if (config_value.dig(*name_array) & nested_elements.flatten).present?
            parent_checked = true
        else
            disabled_class = "disabled"
        end
        name_arr_for_id = name_array.join('_')
        parent_id = name_arr_for_id + parent_label_name
        html_ele = render_nested_elements_as_list(ele_name,parent_dom_type,"",parent_checked,"nested",false,parent_id)
        html_ele.concat(label_tag(t("closure_rules.#{parent_label_name}"),nil,{class: "conditions-name",for: parent_id}))
        html_ele.concat("<ul class = 'nested-list #{disabled_class}'>".html_safe)
        nested_elements.each do |child_ele|
            child_dom_type = child_ele.first
            child_value = child_ele.last
            child_id = name_arr_for_id + child_value
            checked = parent_checked ? config_value.dig(*name_array)&.include?(child_value) : false
            html_ele.concat("<li>#{render_nested_elements_as_list(ele_name,child_dom_type,child_value,checked,"child",!parent_checked,child_id)}".html_safe)
            html_ele.concat("#{label_tag(t("closure_rules.#{child_value}", **Helpdesk::TicketStatus.default_statuses_custom_name), nil, {class: "conditions-name", for: child_id})}</li>".html_safe)
        end
        html_ele.concat('</ul>'.html_safe)
    end

    def render_nested_elements_as_list(ele_name,ele_dom_type,ele_value,checked,class_name,disabled,ele_id)
        case ele_dom_type
        when :checkbox
            check_box_tag(ele_name,ele_value,checked,{class: class_name,disabled: disabled,id: ele_id}) 
        when :radiobutton 
            radio_button_tag(ele_name,ele_value,checked,{class: class_name,disabled: disabled,id: ele_id}) 
        end
    end

    def name_construction(name_construction_arr)
        ele_name = name_construction_arr.shift.to_s 
        name_construction_arr.each do |ele|
            ele_name.concat("[#{ele.to_s}]")
        end
        ele_name.concat("[]")
    end
end