module Itil::RequesterGroupHelper
  def create_requester_group(account, options = {})
		filters = options[:filters] || [{"name" => "departments", "operator" => "includes_any", "value" => "4"}]
    requester_group = FactoryBot.build(:itil_requester_group, name: options[:name] || Faker::Lorem.characters(number: 30),
                                        description: Faker::Lorem.paragraph,
                                        account_id: account.id,
																				workspace_id: options[:workspace_id] || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
                                        filter_data: {match_type: options[:match_type] || "all", filters: filters})
    requester_group.save
    requester_group
  end

	def add_requester_group(account,params={})
    	@requester1 = add_new_user(account)
    	@requester2 = add_new_user(account)

      filters = params[:filters] || [{"name"=>"departments", "operator"=>"includes_any", "value"=>"4"}, {"name"=>"reporting_manager_id", "operator"=>"includes_any", "value"=>["#{@requester1.id}", "#{@requester2.id}"]}]
    	requester_group = FactoryBot.build(:itil_requester_group,:name =>Faker::Lorem.characters(number: 30),
                                        :description =>Faker::Lorem.paragraph,
                                        :account_id => account.id,
																				workspace_id: params[:workspace_id] || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
                                        :filter_data => {:match_type=> params[:match_type] || "all", :filters=> filters })
    	requester_group.save(validate: false)

    	2.times {
      		rg_mapping = FactoryBot.build(:itil_requester_group_mapping,:requester_id => add_new_user(account).id,
                                     :account_id => account.id,
                                     :group_id => requester_group.id)
      		rg_mapping.save(validate: false)
    	}
    	requester_group
  	end

  def add_manual_requester_group(account, options = {})
    requester_group = FactoryBot.build(:itil_requester_group, name: "#{options[:name_prefix]}#{Faker::Lorem.characters(number: 30)}",
      description: Faker::Lorem.paragraph,
      workspace_id: options[:workspace_id] || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
      account_id: account.id,
      manual_addition: true
    )
    requester_group.save(validate: false)

    if options[:requester_id]
      options[:requester_id].each do|id|
        rg_mapping = FactoryBot.build(:itil_requester_group_mapping, requester_id: id,
          account_id: account.id,
          group_id: requester_group.id
        )
        rg_mapping.save(validate: false)
      end
    end
    requester_group
  end

end
