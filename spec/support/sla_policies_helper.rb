module SlaPoliciesHelper

	def create_v2_sla_policy(new_agent, cond_data = {'all': [{'name' => 'impact', 'operator' => 'includes', 'value' => ["#{TicketConstants::IMPACT_KEYS_BY_NAME["low"]}", "#{TicketConstants::IMPACT_KEYS_BY_NAME["medium"]}"], 'evaluate_on' => 'ticket'}]})
		sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id,
      	datatype: {ticket_type: 'text'}, conditions: cond_data,
      	escalations: {'response' => {'1' => {time: '900', agents_id: ["#{@agent.id}"], 'ag_list' => ["#{@agent.id}"]}},
                      'resolution' => {'1' => {time: '900', agents_id: ["#{new_agent.id}"], 'ag_list' => ["#{new_agent.id}"]}}
                      })
    	sla_policy.save(validate: false)
    	details = {'4' => {level: 'urgent'}, '3' => {level: 'high'}, '2' => {level: 'medium'}, '1' => {level: 'low'}}
    	details.each_pair do |k, v|
        sla_details = FactoryBot.build(:sla_details, name: "SLA for #{v[:level]} priority", priority: "#{k}", response_time: '900', resolution_time: '900',
                                   account_id: @account.id, override_bhrs: 'false', escalation_enabled: '1', sla_policy_id: sla_policy.id)
         sla_details.save(validate: false)
       	end
    	sla_policy.reload
   end

	def sla_detail_ids(sla_policy)
		ids = []
		sla_policy.reload
		sla_policy.sla_details.each do |detail|
			ids << detail.id
		end
		ids
	end

	def sla_details(ids=[])
		{
			"0"=> { :name=>"SLA for urgent priority", :priority=>"4", :id=>ids[0] || "", :response_time=>"900", :resolution_time=>"900", 
			 	                     :override_bhrs=>"false", :escalation_enabled=>"1"},
            "1"=> { :name=>"SLA for high priority", :priority=>"3", :id=>ids[1] || "", :response_time=>"3600", :resolution_time=>"7200 ", 
                             	     :override_bhrs=>"false", :escalation_enabled=>"1"}, 
            "2"=> { :name=>"SLA for medium priority", :priority=>"2", :id=>ids[2] || "", :response_time=>"86400", :resolution_time=>"172800", 
                             	     :override_bhrs=>"false", :escalation_enabled=>"1"},
			"3"=> { :name=>"SLA for low priority", :priority=>"1", :id=>ids[3] || "", :response_time=>"2592000", :resolution_time=>"5184000", 
							 	     :override_bhrs=>"false", :escalation_enabled=>"1"}
		}
	end

  def sla_details_select_option
    {
      "0"=> { :response_time=>"60", :resolution_time=>"60" },
      "1"=> { :response_time=>"2592000", :resolution_time=>"2592000"},
      "2"=> { :response_time=>"60", :resolution_time=>"60"},
      "3"=> { :response_time=>"2592000", :resolution_time=>"2592000"}
    }
  end

	def sla_policies(agent_1,agent_2,options={})
		{
			:name => options[:name] || "", 
			:id=> options[:id] || "", 
			:description => options[:description] || Faker::Lorem.paragraph,
            :datatype => {:ticket_type => "text"}, 
            conditions: migrate_to_v2_cond({'ticket_type' => options[:ticket_type].present? ? ["#{options[:ticket_type]}"] : '', 'company_id' => '',
                            'requested_parent_catalog_item' => (options[:requested_parent_catalog_item].presence || {}),
                            'requested_parent_catalog_category' => (options[:requested_parent_catalog_category].presence || '')}),
            :escalations => { "response" =>{"1"=>{:time =>"0", :agents_id =>["#{@agent.id}"]}}, 
			                  "resolution" =>{"1"=>{:time =>"0", :agents_id =>["#{agent_1}"]},"2"=>{:time =>"1800", :agents_id =>["#{agent_2}"]}}
			                }
		}
	end

  def sla_policies_without_condition(agent_1, agent_2, options = {})
    {
      name: options[:name] || '',
      id: options[:id] || '',
      description: options[:description] || Faker::Lorem.paragraph,
      datatype: { ticket_type: 'text'},
      conditions: {},
      escalations: { 'response' => { '1' => { time: '0', agents_id: ["#{@agent.id}"] } },
                      'resolution' => { '1' => { time: '0', agents_id: ["#{agent_1}"] }, '2' => { time: '1800', agents_id: ["#{agent_2}"] } }
                    }
    }
  end

	def cond_v2_sla_policies(agent1, agent2, options = {})
		{
		  name: options[:name] || "created by #{Faker::Name.name}",
		  id: options[:id] || '',
		  description: options[:description] || Faker::Lorem.paragraph,
		  datatype: {ticket_type: 'text'},
		  conditions: options[:cond_data],
		  escalations: { 'response' => {'1' => {time: '0', agents_id: ["#{@agent.id}"]}},
		                  'resolution' => {'1' => {time: '0', agents_id: ["#{agent1}"]}, '2' => {time: '1800', agents_id: ["#{agent2}"]}}
		              }
		}
	end

	def sla_policies_with_nested_rules(agent_1,agent_2,options={})
		{
			:name => options[:name] || "", 
			:id=> options[:id] || "", 
			:description => options[:description] || Faker::Lorem.paragraph,
            :datatype => {:ticket_type => "text"}, 
            conditions: migrate_to_v2_cond({'ticket_type' => options[:ticket_type].present? ? ["#{options[:ticket_type]}"] : '', 'company_id' => '',
                            'requested_parent_catalog_item' => (options[:requested_parent_catalog_item].presence || {}),
                            'requested_parent_catalog_category' => (options[:requested_parent_catalog_category].presence || ''),
                            'category' => { nested_rules: [ { name: 'sub_category', value: 'Computer' } ]}}), 
            :escalations => { "response" =>{"1"=>{:time =>"0", :agents_id =>["#{@agent.id}"]}}, 
			                  "resolution" =>{"1"=>{:time =>"0", :agents_id =>["#{agent_1}"]},"2"=>{:time =>"1800", :agents_id =>["#{agent_2}"]}}
			                }
		}
	end

  def migrate_to_v2_cond(conditions)
    # rubocop:disable all
    return conditions if cond_v2?(conditions)
    match_conditions = []
    conditions.each do |cond_key, cond_val|
      case cond_key
      when 'department_id', 'group_id', 'source'
        match_conditions << { name: cond_key, evaluate_on: 'ticket', operator: 'includes', value: cond_val }
      when 'ticket_type'
        parent_cond = { name: 'ticket_type', evaluate_on: 'ticket', operator: 'includes', value: cond_val }
        subconditions_arr = []
        subconditions_arr << { name: 'requested_parent_catalog_item', evaluate_on: 'ticket', operator: 'includes', value: conditions['requested_parent_catalog_item']['ids'], parent_name: 'service_request' } if conditions.key?('requested_parent_catalog_item')
        subconditions_arr << { name: 'requested_parent_catalog_category', evaluate_on: 'ticket', operator: 'includes', value: conditions['requested_parent_catalog_category'], parent_name: 'service_request' } if conditions.key?('requested_parent_catalog_category')
        if subconditions_arr.present?
          parent_cond['subcondition_data'] = {}
          parent_cond['subcondition_data']['any'] = subconditions_arr
        end
        match_conditions << parent_cond
      when 'category'
        if cond_val.key?(:value) && cond_val[:value].present?
          if cond_val[:value].eql?('--')
            match_conditions << { name: 'category', evaluate_on: 'ticket', operator: 'is_any_value' }
          else
            match_conditions << { name: 'category', evaluate_on: 'ticket', operator: 'includes', value: cond_val[:value] }
          end
        end
        (cond_val[:nested_rules] || []).each do |nest_cond|
          next if nest_cond[:value].empty?
          if nest_cond[:value].eql?('--')
            match_conditions << { name: nest_cond[:name], evaluate_on: 'ticket', operator: 'is_any_value' }
          else
            match_conditions << { name: nest_cond[:name], evaluate_on: 'ticket', operator: 'includes', value: nest_cond[:value] }
          end
        end
      end
    end
    # rubocop:enable all
    { all: match_conditions }.to_json
  end

  def cond_v2?(conditions)
    conditions.present? && (conditions.key?(:all) || conditions.key?(:any) || conditions.key?('all') || conditions.key?('any'))
  end
end