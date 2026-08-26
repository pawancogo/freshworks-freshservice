module Itil::ObserverRulesHelper

      def rule_name(module_type)
        Itil::VaRule::MODULE_HASH[module_type]
      end

      def observer_rules_list
         rules = [['ticket_rules', t('admin.observer_rules.ticket_rules'), itil_ticket_observer_index_path]]
         if(current_account.features_included?(:itil_modules))
            itil_rules =[['problem_rules', t('admin.observer_rules.problem_rules'), itil_problem_observer_index_path],
              ['change_rules', t('admin.observer_rules.change_rules'), itil_change_observer_index_path],
              ['release_rules', t('admin.observer_rules.release_rules'), itil_release_observer_index_path]]
           rules.concat(itil_rules)   
         end
         
         ul rules.map{ |t|
                  next if !t[4].nil? && !t[4]
                  link_to t[1], "##{t[0]}", "data-remote-load" => t[2], :id => "#{t[0]}Tab", "rel" => "custom_field_tab_titles"
                }, { :class => "tabs", "data-tabs" => "tabs" }
     end

     def success_feature_buttons
      if(Account.current.dispatcher_observer_disabled?)
        %(<div class='btn-group pull-left disabled' id = 'new_observer' ><a class='btn btn-primary' disabled href='#'>#{t('helpdesk.tickets.friendly_status.new')} &nbsp;<span class="caret"></span></a>"
        </div>).to_s.html_safe
        
      else
        %(<div class='btn-group pull-left' id = 'new_observer'><a class='btn btn-primary dropdown-toggle' data-toggle='dropdown' href='#'>#{t('helpdesk.tickets.friendly_status.new')} &nbsp;<span class="caret"></span></a>"
        #{content_tag(:ul, 
                  [ content_tag(:li, link_to(t('admin.observer_rules.ticket_rule'), new_itil_ticket_observer_path, :class => "padding6")),
                    content_tag(:li, link_to(t('admin.observer_rules.problem_rule'), new_itil_problem_observer_path, :class => "padding6")),
                    content_tag(:li, link_to(t('admin.observer_rules.change_rule'), new_itil_change_observer_path, :class => "padding6")),
                    content_tag(:li, link_to(t('admin.observer_rules.release_rule'), new_itil_release_observer_path, :class => "padding6"))
            ].join.html_safe, :class => "dropdown-menu itil_small_dropdown").to_s.html_safe}
            </div>).to_s.html_safe
      end
      
     end

     def failure_feature_buttons
      %(
          <div class="span6 pull-right pagination-right header_buttons align-right" >
          #{link_to 'New Rule', new_itil_ticket_observer_path, :class => "btn btn-primary btn-info itil_hide #{'disabled' if Account.current.dispatcher_observer_disabled? }"}
          </div>
        ).to_s.html_safe
     end

end