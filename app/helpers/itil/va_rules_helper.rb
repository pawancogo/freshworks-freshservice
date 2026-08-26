module Itil::VaRulesHelper
	def va_rules_list
         rules = [['ticket_rules', t('admin.observer_rules.ticket_rules'), itil_ticket_va_index_path]]
         if(current_account.features_included?(:itil_modules))
            itil_rules =[['change_rules', t('admin.observer_rules.change_rules'), itil_change_va_index_path]]
           rules.concat(itil_rules)   
         end
         
         ul rules.map{ |t|
                  next if !t[4].nil? && !t[4]
                  link_to t[1], "##{t[0]}", "data-remote-load" => t[2], :id => "#{t[0]}Tab", "rel" => "custom_field_tab_titles"
                }, { :class => "tabs", "data-tabs" => "tabs" }
     end

    def success_feature_buttons
        %(<div class='btn-group pull-left dropdown-toggle' id = 'new_va'><a class="btn btn-primary #{'disabled' if Account.current.dispatcher_observer_disabled?}" data-toggle='dropdown' href='#'>New<span class='caret'></span></a>"
        #{content_tag(:ul, 
                  [ content_tag(:li, link_to("Ticket Rule", new_itil_ticket_va_path, :class => "padding6")),
                    content_tag(:li, link_to("Change Rule", new_itil_change_va_path, :class => "padding6"))
            ].join.html_safe, :class => "dropdown-menu itil_small_dropdown").to_s.html_safe}
        </div>).to_s.html_safe
     end

     def failure_feature_buttons
      %(
          <div class="span6 pull-right pagination-right header_buttons align-right" >
          #{link_to 'New Rule', new_itil_ticket_va_path, :class => "btn btn-primary btn-info itil_hide #{'disabled' if Account.current.dispatcher_observer_disabled? }"}
          </div>
        ).to_s.html_safe
     end
end
