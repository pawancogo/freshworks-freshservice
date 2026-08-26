module Itil::AutomationsHelper

    %w(ticket problem change release).each do |module_type|
        define_method("create_#{module_type}_observer_rule") do |params = {}|
            va_rule = build_observer_rule(module_type, params)
            va_rule.save(validate: false)
            va_rule
        end
    end

    %w(ticket change).each do |module_type| 
        define_method("create_#{module_type}_va_rule") do |params = {}|
            va_rule = build_va_rule(module_type, params)
            va_rule.save(validate: false)
            va_rule
        end
    end

    #should get params from Factory/builded va_rules object through factory
    def test_observer_va_params module_type, params
        { 
            :type=>"virtual_agents",
            :va_rule => { 
                :name => "#{module_type} observer rule - created by #{Faker::Name.name}",
                :description => Faker::Lorem.sentence(word_count: 3), 
                :match_type => "all" },
            :event_data=>[{
                :name => "priority",
                :from => "--",
                :to => "--" }].to_json,
            :event => "end",
            :performer_data => { "type" => "3" },
            :filter_data=>[{
                :name=>"ticket_type", 
                :operator=>"is", 
                :value=>"Question"}].to_json,
            :filter=>"end",
            :name=>"priority",
            :operator =>"is",
            :value=>"1",
            :action_data => (params[:action_data] || [{
                :name=>"priority", 
                :value=>"1"}]).to_json,
            :rule_type => params[:rule_type] || get_observer_rule_type(module_type) 
        }
    end

    #should get params from Factory/builded va_rules object through factory
    def test_observer_va_params_with_sub_condition module_type, params
        { 
            :type=>"virtual_agents",
            :va_rule => { 
                :name => "#{module_type} observer rule - created by #{Faker::Name.name}",
                :description => Faker::Lorem.sentence(word_count: 3), 
                :match_type => "all" },
            :event_data=>[{
                :name => "priority",
                :from => "--",
                :to => "--" }].to_json,
            :event => "end",
            :performer_data => { "type" => "3" },
            :filter_data => [{
                                 :name => "requested_catalog_items",
                                 :operator => "includes_any",
                                 :value => "30",
                                 :subconditions => {
                                     "30" => "[{\"name\":\"cost\",\"field_type\":\"cost\",\"operator\":\"is\",\"value\":\"2\"}]"
                                 }
                             }].to_json,
            :filter=>"end",
            :name=>"priority",
            :operator =>"is",
            :value=>TicketConstants::PRIORITY_KEYS_BY_NAME["low"],
            :action_data => (params[:action_data] || [{
                :name=>"priority", 
                :value=>TicketConstants::PRIORITY_KEYS_BY_NAME["low"]}]).to_json,
            :rule_type => params[:rule_type] || get_observer_rule_type(module_type) 
        }
    end
    def test_observer_va_params_with_nested_rule module_type, params

        { 
            :type=>"virtual_agents",
            :va_rule => { 
                :name => "#{module_type} observer rule - created by #{Faker::Name.name}",
                :description => Faker::Lorem.sentence(word_count: 3), 
                :match_type => "all" },
            :event_data=>[{
                :name => "priority",
                :from => "--",
                :to => "--" }].to_json,
            :event => "end",
            :performer_data => { "type" => "3" },
            :filter_data => [{
                                 :name => "requested_catalog_items",
                                 :operator => "includes_any",
                                 :value => "30",
                                 :subconditions => {
                                     "30" => "[{\"name\":\"cost\",\"field_type\":\"cost\",\"operator\":\"is\",\"value\":\"2\"}]"
                                 }
                             }, {
                                 :name=>"category",
                                 :field_type=>"default_category",
                                 :operator=>"is",
                                 :value=>"Hardware",
                                 :rule_type=>"nested_rule",
                                 :from_nested_rules=>"[{\"name\":\"sub_category\",\"value\":\"Computer\"},{\"name\":\"item_category\",\"value\":\"Mac\"}]",
                                 :to_nested_rules=>"[{\"name\":\"sub_category\",\"value\":\"Computer\"},{\"name\":\"item_category\",\"value\":\"Mac\"}]"
                             }].to_json,
            :filter=>"end",
            :name=>"priority",
            :operator =>"is",
            :value=>TicketConstants::PRIORITY_KEYS_BY_NAME["low"],
            :action_data => (params[:action_data] || [{
                :name=>"priority", 
                :value=>TicketConstants::PRIORITY_KEYS_BY_NAME["low"]}]).to_json,
            :rule_type => params[:rule_type] || get_observer_rule_type(module_type) 
        }
    end

    def test_va_rules_params module_type, params
        {
            :module => params[:rule_type] || get_va_rule_type(module_type),
            :module_type => module_type,
            :id => params[:id],
            :type => "virtual_agents",
            :va_rule => {
                :name => "#{module_type} dispatchr rule - created by #{Faker::Name.name}",
                :description => Faker::Lorem.sentence(word_count: 2),
                :match_type => "all"
            },
            :filter_data => [{
                :name => "subject",
                :operator => "is",
                :value => "test"
            }].to_json,
            :operator => "is",
            :filter => "end",
            :action_data => (params[:action_data] || [{
                :name => "priority",
                :value => 1
            }]).to_json,
            :name => "priority",
            :value => 1,
            :action => "end"
        }
    end

    def test_va_rule_with_sub_condition module_type, params

        {
            :module => params[:rule_type] || get_va_rule_type(module_type),
            :module_type => module_type,
            :id => params[:id],
            :type => "virtual_agents",
            :va_rule => {
                :name => "#{module_type} dispatchr rule - created by #{Faker::Name.name}",
                :description => Faker::Lorem.sentence(word_count: 2),
                :match_type => "all"
            },
            :filter_data => [{
                                 :name => "requested_catalog_items",
                                 :operator => "includes_any",
                                 :value => "30",
                                 :subconditions => {
                                     "30" => "[{\"name\":\"cost\",\"field_type\":\"cost\",\"operator\":\"is\",\"value\":\"2\"}]"
                                 }
                             }].to_json,
            :operator => "includes_any",
            :filter => "end",
            :action_data => (params[:action_data] || [{
                                                          :name => "priority",
                                                          :value => 1
                                                      }]).to_json,
            :name => "priority",
            :value => 1,
            :action => "end"
        }
    end

    def test_va_rule_with_nested_rule module_type, params

        {
            :module => params[:rule_type] || get_va_rule_type(module_type),
            :module_type => module_type,
            :id => params[:id],
            :type => "virtual_agents",
            :va_rule => {
                :name => "#{module_type} dispatchr rule - created by #{Faker::Name.name}",
                :description => Faker::Lorem.sentence(word_count: 2),
                :match_type => "all"
            },
            :filter_data => [{
                                 :name => "requested_catalog_items",
                                 :operator => "includes_any",
                                 :value => "30",
                                 :subconditions => {
                                     "30" => "[{\"name\":\"cost\",\"field_type\":\"cost\",\"operator\":\"is\",\"value\":\"2\"}]"
                                 }
                             }, {
                                 :name=>"category",
                                 :field_type=>"default_category",
                                 :operator=>"is",
                                 :value=>"Hardware",
                                 :rule_type=>"nested_rule",
                                 :nested_rules=>"[{\"name\":\"sub_category\",\"value\":\"Computer\"},{\"name\":\"item_category\",\"value\":\"Mac\"}]"
                             }].to_json,
            :operator => "includes_any",
            :filter => "end",
            :action_data => (params[:action_data] || [{
                                                          :name => "priority",
                                                          :value => 1
                                                      }]).to_json,
            :name => "priority",
            :value => 1,
            :action => "end"
        }
    end

    def get_va_rule_type module_type
        module_type.eql?("ticket") ? Va::Config::BUSINESS_RULE : eval("Va::Config::#{module_type.upcase}_VA_RULE")
    end

    def get_observer_rule_type module_type
        module_type.eql?("ticket") ? Va::Config::OBSERVER_RULE : eval("Va::Config::#{module_type.upcase}_OBSERVER_RULE")
    end

    protected

        def build_observer_rule(module_type, params)
            rule_type = params[:rule_type] || get_observer_rule_type(module_type)
            FactoryBot.build(:itil_va_rule, 
                :name => "#{module_type} observer rule - created by #{Faker::Name.name}", 
                :description => Faker::Lorem.sentence(word_count: 2),
                :match_type => "all",
                :action_data => [{
                    :name => "priority", 
                    :value => "3"}],
                :filter_data => {
                    :events => [{
                        :name => "priority", 
                        :from => "--", 
                        :to =>"--"}],
                    :performer => { "type" => "1"},
                    :conditions => [{
                        :name => "subject", 
                        :operator => "is", 
                        :value => "priority"}]},
                :account_id => params[:account_id],
                :rule_type => rule_type)
        end

        def build_va_rule module_type, params
            FactoryBot.build(:itil_va_rule, 
                :name=>"#{module_type} dispatchr rule - created by #{Faker::Name.name}",
                :description => Faker::Lorem.sentence(word_count: 2),
                :action_data => [{:name=> "priority", :value=>"3"}],
                :filter_data => [{:name=>"ticket_type", :operator=>"is", :value=>"Question"}],
                :account_id => params[:account_id],
                :rule_type => params[:rule_type] || get_va_rule_type(module_type) )
        end

end