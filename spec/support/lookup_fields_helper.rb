require "#{Rails.root}/spec/support/itil/catalog_item_helper.rb"
module LookupFieldsHelper
  include Catalog::ItemHelper
  REQUESTER_NAME_1 = "1_requester_test_lookup_field"
  REQUESTER_NAME_2 = "2_requester_test_lookup_field"
  REQUESTER_NAME_3 = '3_requester_test_lookup_field'
  REQUESTER_NAME_4 = '4_requester_test_lookup_field'
  AGENT_NAME_1 = "1_agent_test_lookup_field"
  AGENT_NAME_2 = "2_agent_test_lookup_field"
  AGENT_NAME_3 = "3_agent_test_lookup_field"
  ASSET_NAME_1 = "1_asset_test_lookup_field"
  ASSET_NAME_2 = "2_asset_test_lookup_field"
  ALL_USER_NAME_1 = "1_all_user_test_lookup_field"
  ALL_USER_NAME_2 = "2_all_user_test_lookup_field"
  DEPARTMENT_NAME = "department_test_lookup_field"
  VENDOR_NAME = "vendor_test_lookup_field"
  REQUESTER_GROUP_NAME = Faker::Lorem.characters(number: 30)
  LOCATION_NAME = Faker::Address.city
  AGENT_GROUP_NAME = Faker::Lorem.characters(number: 30)

  def create_requester_for_lookup_fields (condition_filters, with_conditions)
    if(with_conditions)
      test_requester_group = FactoryBot.build(:itil_requester_group, name: REQUESTER_GROUP_NAME, description: Faker::Lorem.paragraph, 
        account_id: @account.id, :filter_data => {:match_type=>"all", :filters=>[{"name"=>"departments", "operator"=>"includes_any", "value"=>"#{condition_filters[:department_id]}"}]})
      test_requester_group.save(validate: false)     
      test_requester ||= add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_1}", location_id: condition_filters[:location_id], name: "#{REQUESTER_NAME_1}"})
      requester_group_mapping = FactoryBot.build(:itil_requester_group_mapping,:requester_id => test_requester.id,
                              :account_id => @account.id,
                              :group_id => test_requester_group.id)
      requester_group_mapping.save(validate: false)
    else
      test_requester ||= add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_2}",name: "#{REQUESTER_NAME_2}"})
    end
  end

  def create_agents_for_lookup_fields (condition_filters, with_conditions)
    agent_role = @account.roles.find_by(name: SpecConstants::AGENT)
    if(with_conditions)
      test_agent = add_agent(@account, {location_id:condition_filters[:location_id], group_id:condition_filters[:agent_group_id],
                    role_ids: [agent_role.id], privileges:agent_role.privileges, name:"#{AGENT_NAME_1}"
                    })
    else
      test_agent = add_agent(@account, {
        role_ids:[agent_role.id], privileges:agent_role.privileges, name:"#{AGENT_NAME_2}"
        })
    end
  end
  def create_assets_for_lookup_fields (condition_filters, with_conditions)
    if(with_conditions)
      test_ci = create_config_item({ci_type_id:condition_filters[:ci_type_id], location_id:condition_filters[:location_id],
                      department_id: condition_filters[:department_id], name:"#{ASSET_NAME_1}"
                   })
    else
      test_ci = create_config_item({name:"#{ASSET_NAME_2}"})
    end
  end

  def create_all_users_for_lookup_fields (condition_filters, with_conditions)
    if(with_conditions)
      test_all_users = add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_1}", location_id: condition_filters[:location_id], name:"#{ALL_USER_NAME_1}"})
    else
      test_all_users = add_new_user(@account, {email: "#{Faker::Name.first_name}@#{@domain_name_2}", name:"#{ALL_USER_NAME_2}"})
    end
  end

  def create_departments_for_lookup_fields
    @account.departments.create(name: "#{DEPARTMENT_NAME}")
  end

  def create_vendors_for_lookup_fields
    @account.itil_vendors.create(name: "#{VENDOR_NAME}")
  end

  def create_locations_for_lookup_fields
    @account.cmdb_locations.create(name: "#{LOCATION_NAME}")
  end

  def create_agent_groups_for_lookup_fields(condition_filters)
    @group = @account.groups.create(name: "#{AGENT_GROUP_NAME}")
    @group.agent_groups.create(group_id: @group.id, observer: false, user_id: condition_filters[:user_id])
  end

  def create_requester_groups_for_lookup_fields
    @requester_group = @account.requester_groups.create(name: "#{REQUESTER_GROUP_NAME}", filter_data: {match_type: 'all', filters: [] })
  end

  def get_condition_filters_for_requesters(with_conditions)
    condition_filters = {}
    if(with_conditions)
      condition_filters[:department_id] ||= @test_department.id
      condition_filters[:location_id] ||= @account.cmdb_locations.sample.id
      create_requester_for_lookup_fields(condition_filters, with_conditions)
      condition_filters[:requester_group_id] ||= @account.requester_groups.find_by(name: REQUESTER_GROUP_NAME).id
    else
      create_requester_for_lookup_fields(condition_filters, with_conditions)
    end
    condition_filters
  end

  def get_condition_filters_for_agents(with_conditions)
    condition_filters = {}
    if(with_conditions)
      condition_filters[:location_id] ||= @account.cmdb_locations.sample.id
      condition_filters[:agent_group_id] ||= @account.groups.sample.id
      create_agents_for_lookup_fields(condition_filters, with_conditions)
    else
      create_agents_for_lookup_fields(condition_filters, with_conditions)
    end
    condition_filters
  end

  def get_condition_filters_for_assets(with_conditions)
    condition_filters = {}
    if(with_conditions)
      condition_filters[:department_id] ||= @test_department.id
      condition_filters[:location_id] ||= @account.cmdb_locations.sample.id
      condition_filters[:ci_type_id] ||= @account.ci_types.sample.id
      create_assets_for_lookup_fields(condition_filters, with_conditions)
    else
      create_assets_for_lookup_fields(condition_filters, with_conditions)
    end
    condition_filters
  end
  def get_condition_filters_for_all_users(with_conditions)
    condition_filters = {}
    if(with_conditions)
      condition_filters[:department_id] ||= @test_department.id
      condition_filters[:location_id] ||= @account.cmdb_locations.sample.id
      create_all_users_for_lookup_fields(condition_filters, with_conditions)
    else
      create_all_users_for_lookup_fields(condition_filters, with_conditions)
    end
    condition_filters
  end
  
end
