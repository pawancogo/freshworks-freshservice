
def self.plan_list(all_addons, garden_addons, blossom_addons, estate_addons, forest_addons, blossom_v2_addons, garden_v2_addons, estate_v2_addons, forest_v2_addons, growth_addons, pro_addons, enterprise_addons)
  [
    { name: 'Sprout', amount: plan_price[:sprout][:USD], free_agents: 3, day_pass_amount: 0.00,
      price: plan_price[:sprout], classic: 1, display_name: "Sprout" },
    { name: 'Blossom', amount: plan_price[:blossom][:USD], free_agents: 0, day_pass_amount: 2.00, addons: blossom_addons,
      price: plan_price[:blossom], classic: 1, display_name: "Blossom" },
    { name: 'Garden', amount: plan_price[:garden][:USD], free_agents: 0, day_pass_amount: 4.00, addons: garden_addons,
      price: plan_price[:garden], classic: 1, display_name: "Garden" },
    { name: 'Estate', amount: plan_price[:estate][:USD], free_agents: 0, day_pass_amount: 5.00, addons: estate_addons,
      price: plan_price[:estate], classic: 1, display_name: "Estate" },
    { name: "ESM", amount: plan_price[:esm][:USD], free_agents: 0, day_pass_amount: 2.00, addons: [],
      price: plan_price[:esm], classic: 1, display_name: "ESM" },
    { name: "Forest", amount: 99, free_agents: 0, day_pass_amount: 8.00, addons: forest_addons,
      price: plan_price[:forest], classic: 1, display_name: "Forest" },
    { name: "BlossomFeb2018", amount: plan_price[:blossom_feb2018][:USD], classic: 1, free_agents: 0, day_pass_amount: 2.00,
			addons: blossom_v2_addons, price: plan_price[:blossom_feb2018], display_name: "Blossom" },
    { name: "GardenFeb2018", amount: plan_price[:garden_feb2018][:USD], classic: 1, free_agents: 0, day_pass_amount: 4.00,
			addons: garden_v2_addons, price: plan_price[:garden_feb2018], display_name: "Garden" },
    { name: "EstateFeb2018", amount: plan_price[:estate_feb2018][:USD], classic: 1, free_agents: 0, day_pass_amount: 5.00,
			addons: estate_v2_addons, price: plan_price[:estate_feb2018], display_name: "Estate" },
    { name: "ForestFeb2018", amount: plan_price[:forest_feb2018][:USD], classic: 1, renewal_period: 12, free_agents: 0, day_pass_amount: 10.00,
			addons: forest_v2_addons, price: plan_price[:forest_feb2018], display_name: "Forest" },
    { name: 'Starter', amount: plan_price[:starter][:USD], free_agents: 0, day_pass_amount: 3.00, addons: [],
      price: plan_price[:starter], display_name: "Starter" },
    { name: 'Growth', amount: plan_price[:growth][:USD], free_agents: 0, day_pass_amount: 7.00,
			addons: growth_addons, price: plan_price[:growth], display_name: "Growth" },
    { name: 'Pro', amount: plan_price[:pro][:USD], free_agents: 0, day_pass_amount: 14.00,
			addons: pro_addons, price: plan_price[:pro], display_name: "Pro" },
    { name: "Enterprise", amount: plan_price[:enterprise][:USD], free_agents: 0, day_pass_amount: 18.00,
			addons: enterprise_addons, price: plan_price[:enterprise], display_name: "Enterprise" },
    { name: "Deprecated_Essentials", amount: plan_price[:deprecated_essentials][:USD], free_agents: 0, day_pass_amount: 5.00,
			addons: [], price: plan_price[:essentials], display_name: "Deprecated_Essentials" },
    { name: "Core", amount: plan_price[:core][:USD], free_agents: 0, day_pass_amount: 5.00,
      price: plan_price[:core], display_name: "Core" },
    { name: "BusinessTeamPro", amount: plan_price[:core][:USD], free_agents: 0, day_pass_amount: 5.00,
      price: plan_price[:core], display_name: "Pro" }
  ]
end

def self.plan_price
	{
		sprout: { USD: 0.0, AUD: 0.0, EUR: 0.0, GBP: 0.0, INR: 0.0, BRL: 0.0, ZAR: 0.0 },
		blossom: { USD: 29.0, AUD: 40.0, EUR: 25.0, GBP: 20.0, INR: 1199.0, BRL: 120.0, ZAR: 433 },
		garden: { USD: 49.0, AUD: 70.0, EUR: 40.0, GBP: 35.0, INR: 2499.0, BRL: 204.0, ZAR: 733 },
		estate: { USD: 79.0, AUD: 100.0, EUR: 60.0, GBP: 55.0, INR: 3499.0, BRL: 329.0, ZAR: 1183 },
		esm: { USD: 59.0, AUD: 79.0, EUR: 45.0, GBP: 45.0, INR: 2999.0, BRL: 284.0, ZAR: 995 },
		forest: { USD: 99.0, AUD: 140.0, EUR: 75, GBP: 70, INR: 4499, BRL: 412.0, ZAR: 1483 },
		blossom_feb2018: { USD: 19.0, AUD: 29.0, EUR: 22.0, GBP: 16.0, INR: 999.0, BRL: 79, ZAR: 299 },
		garden_feb2018: { USD: 49, AUD: 69, EUR: 42, GBP: 36, INR: 2499, BRL: 199, ZAR: 749 },
		estate_feb2018: { USD: 79, AUD: 108, EUR: 62, GBP: 57, INR: 3499, BRL: 329, ZAR: 1199 },
		forest_feb2018: { USD: 99, AUD: 140, EUR: 77, GBP: 72, INR: 4499, BRL: 399, ZAR: 1499 },
		starter: { USD: 19.0, AUD: 25.0, EUR: 15.0, GBP: 15.0, INR: 1399.0, BRL: 105, ZAR: 290 },
		growth: { USD: 49, AUD: 70, EUR: 40, GBP: 40, INR: 3599, BRL: 275, ZAR: 750 },
		pro: { USD: 95, AUD: 135, EUR: 80, GBP: 75, INR: 6999, BRL: 495, ZAR: 1365 },
		enterprise: { USD: 119, AUD: 175, EUR: 105, GBP: 95, INR: 8799, BRL: 605, ZAR: 1670 },
		deprecated_essentials: { USD: 39, AUD: 59, EUR: 39, GBP: 35, INR: 3099 },
		core: { USD: 69, AUD: 111, EUR: 69, GBP: 56, INR: 5999 },
        businessteampro: { USD: 39, AUD: 59, EUR: 39, GBP: 35, INR: 3099 }
	}
end

def self.currencies
	[
		{ :name => "USD", :billing_site => "freshgenie-test", :exchange_rate => 1,
			:billing_api_key => "y1m6eI34T4MPMLuEs2WdOOOKBYldG7yr"},
		{ :name => "EUR", :billing_site => "freshgenie-eur-test", :exchange_rate => 1.131,
				:billing_api_key => "test_1sTd4K5cuo3zkDSEW2HZ4aS2JdDUarnEr"}, 
		{ :name => "INR", :billing_site => "freshgenie-inr-test", :exchange_rate => 0.0139,
			:billing_api_key => "test_OfrBxKcScRMwRAYRo1cuBB8cd2EqxVccurL"}, 	
		{ :name => "AUD", :billing_site => "freshgenie-aud-test", :exchange_rate => 0.6912,
			:billing_api_key => "test_977giN80H4LHbvMHf7kfiFjoxiAYfymM"},
		{ :name => "GBP", :billing_site => "freshgenie-gbp-test", :exchange_rate => 1.3283,
			:billing_api_key => "test_pJJExck01qpncuL4YBUv1vB9cdEbFZcuq1l"},
		{ :name => "BRL", :billing_site => "freshgenie-brl-test", :exchange_rate => 0.21, :billing_api_key => "test_1CeakafElDhzHeAufOOmdtRVH2PAYH5c"},
		{ :name => "ZAR", :billing_site => "freshgenie-zar-test", :exchange_rate => 0.059, :billing_api_key => "test_9fnmpX5FqbGKcwVWYFWPBoncdSxeJszp6"}
	]
end

unless Account.current
	addon_types = Subscription::Addon::ADDON_TYPES

	# -----------------------------         V1 plan addons starts here
	agent_collision = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Agent Collision'
	  a.amount = 5.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	custom_roles = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Custom Roles'
	  a.amount = 5.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	gamification = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Gamification'
	  a.amount = 5.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	layout_customization = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Layout Customization'
	  a.amount = 49.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:portal_quantity]
	end

	multiple_business_hours = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Multiple Business Hours'
	  a.amount = 5.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	round_robin = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Round Robin'
	  a.amount = 3.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	enterprise_reporting = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Enterprise Reporting'
	  a.amount = 8.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	custom_mailbox = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Custom Mailbox'
	  a.amount = 10.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end
	
	whitelisted_ips = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Whitelisted Ips'
	  a.amount = 10.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	service_catalog = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Service Catalog'
	  a.amount = 10.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	contract = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Contract'
	  a.amount = 10.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	data_centre_hosting = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Data Centre Hosting'
	  a.amount = 10.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	project = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Project'
	  a.amount = 5.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	freshvisuals = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Freshvisuals'
	  a.amount = 10.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	audit_log = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Audit Logs'
	  a.amount = 49.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:on_off]
	end

	sandbox = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Sandbox'
	  a.amount = 99.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:on_off]
	end

	cab_meeting = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Cab Meeting'
	  a.amount = 129.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:on_off]
	end

	# Maintenance Cost Add-on. Currently, available only for GBP site. Needs to be tracked in app as well
	maintenance_cost = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Maintenance Cost'
	  a.amount = 0.0 # cost incurred only in the GBP site.
	  a.renewal_period = 12
	  a.addon_type = addon_types[:on_off]
	end

	all_addons = [ agent_collision, custom_roles, gamification, layout_customization, multiple_business_hours,
					round_robin, enterprise_reporting, custom_mailbox, whitelisted_ips, service_catalog, contract,data_centre_hosting, 
					project,audit_log,freshvisuals]

	garden_addons = all_addons - [ custom_roles, layout_customization, multiple_business_hours, enterprise_reporting ]
	blossom_addons = all_addons - [audit_log,freshvisuals]
	estate_addons = [data_centre_hosting, audit_log, cab_meeting]
	forest_addons = [data_centre_hosting]

	# -----------------------------         V1 plan addons ends here

	# -----------------------------         V2 plan addons starts here

	custom_mailbox_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Custom Mailbox V2'
	  a.amount = 49.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:on_off]
	end

	whitelisted_ips_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Whitelisted Ips V2'
	  a.amount = 49.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:on_off]
	end

	contract_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Contract V2'
	  a.amount = 10.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	custom_roles_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Custom Roles V2'
	  a.amount = 5.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	data_centre_hosting_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Data Centre Hosting V2'
	  a.amount = 10.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	itil_modules_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Itil Modules V2'
	  a.amount = 10.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	layout_customization_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Layout Customization V2'
	  a.amount = 49.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:portal_quantity]
	end

	round_robin_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Round Robin V2'
	  a.amount = 49.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:on_off]
	end

	project_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Project V2'
	  a.amount = 10.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	audit_log_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Audit Logs V2'
	  a.amount = 49.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:on_off]
	end

	sandbox_v2 = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Sandbox V2'
	  a.amount = 99.0
	  a.renewal_period = 1
	  a.addon_type = addon_types[:on_off]
	end

	garden_v2_addons = [custom_mailbox_v2, whitelisted_ips_v2, contract_v2, custom_roles_v2, data_centre_hosting_v2,
									itil_modules_v2, layout_customization_v2, round_robin_v2, project_v2, audit_log_v2]
	blossom_v2_addons = [data_centre_hosting_v2, layout_customization_v2, custom_roles_v2, itil_modules_v2]
	estate_v2_addons = [whitelisted_ips_v2, data_centre_hosting_v2, audit_log_v2, sandbox_v2, cab_meeting]
	forest_v2_addons = [data_centre_hosting_v2]

	# -----------------------------         V2 plan addons starts here
  #
	# -----------------------------         V3 plan addons starts here
	itil_modules_v3 = Subscription::Addon.seed(:name) do |a|
		a.name = 'Itil Modules V3'
		a.amount = 20.0
		a.renewal_period = 1
		a.addon_type = addon_types[:agent_quantity]
  end

	freshvisuals_v3 = Subscription::Addon.seed(:name) do |a|
		a.name = 'Freshvisuals V3'
		a.amount = 10.0
		a.renewal_period = 1
		a.addon_type = addon_types[:agent_quantity]
	end

	api_pack_v3 = Subscription::Addon.seed(:name) do |a|
		a.name = 'Api Pack V3'
		a.amount = 3500.0
		a.renewal_period = 1
		a.addon_type = addon_types[:agent_quantity]
	end

	saas_management = Subscription::Addon.seed(:name) do |a|
	  a.name = 'SaaS Management'
	  a.amount = 1.00
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
	end

	business_agent_type = Subscription::Addon.seed(:name) do |a|
	  a.name = 'Business Agents'
	  a.amount = 0.00
	  a.renewal_period = 1
	  a.addon_type = addon_types[:agent_quantity]
  end

  freddy_copilot = Subscription::Addon.seed(:name) do |a|
		a.name = 'Freddy Copilot'
		a.amount = 0.00
		a.renewal_period = 1
		a.addon_type = addon_types[:agent_quantity]
  end


	freddy = Subscription::Addon.seed(:name) do |a|
		a.name = 'Freddy'
		a.amount = 0.00
		a.renewal_period = 1
		a.addon_type = addon_types[:on_off]
  end

  freddy_enterprise = Subscription::Addon.seed(:name) do |a|
		a.name = 'Freddy Freshservice Enterprise'
		a.amount = 0.00
		a.renewal_period = 1
		a.addon_type = addon_types[:on_off]
	end

	freddy_pro = Subscription::Addon.seed(:name) do |a|
		a.name = 'Freddy Freshservice Pro'
		a.amount = 0.00
		a.renewal_period = 1
		a.addon_type = addon_types[:on_off]
	end

  itam_growth = Subscription::Addon.seed(:name) do |a|
    a.name = 'Freshservice IT Infra Mgmt Growth'
    a.amount = 1356600.00
    a.renewal_period = 1
    a.addon_type = addon_types[:agent_quantity]
  end

  itam_pro = Subscription::Addon.seed(:name) do |a|
    a.name = 'Freshservice IT Infra Mgmt Pro'
    a.amount = 1899300.00
    a.renewal_period = 1
    a.addon_type = addon_types[:agent_quantity]
  end

  itam_enterprise = Subscription::Addon.seed(:name) do |a|
    a.name = 'Freshservice IT Infra Mgmt Enterprise'
    a.amount = 3798500.00
    a.renewal_period = 1
    a.addon_type = addon_types[:agent_quantity]
  end

  itam_addons = [itam_growth, itam_pro, itam_enterprise]
	growth_addons = [itil_modules_v3, freshvisuals_v3] + itam_addons
	pro_addons = [api_pack_v3, saas_management, business_agent_type, freddy_copilot, freddy_pro] + itam_addons
	enterprise_addons = [api_pack_v3, saas_management, business_agent_type, freddy_copilot, freddy_enterprise, freddy, sandbox] + itam_addons

	# -----------------------------         V3 plan addons ends here
  #
	# -----------------------------         Common addons for plans

  common_plan_addons = [maintenance_cost]
	[:blossom, :garden, :estate, :forest].each do |plan|
		eval("#{plan}_v2_addons += common_plan_addons")
		eval("#{plan}_addons += common_plan_addons")
  end

	saas_addons = [saas_management]
	[:estate, :forest].each do |plan|
		eval("#{plan}_v2_addons += saas_addons")
		eval("#{plan}_addons += saas_addons")
	end

	# -----------------------------         Common addons for plans ends here

	SubscriptionPlan.seed_many(:name, plan_list(all_addons, garden_addons, blossom_addons,estate_addons,forest_addons,
		blossom_v2_addons, garden_v2_addons, estate_v2_addons, forest_v2_addons, growth_addons, pro_addons, enterprise_addons))

	Subscription::Currency.seed_many(:name, currencies)

	# -----------------------------         V1 asset packets
	Itil::AssetPlan.seed_many(:name,[
		{ :name => '100 Packet', :size => 100, :amount => 50, :classic => 1},
		{ :name => '300 Packet', :size => 300, :amount => 150, :classic => 1},
		{ :name => '500 Packet', :size => 500, :amount => 250, :classic => 1},
		{ :name => '1000 Packet', :size => 1000, :amount => 400, :classic => 1},
		{ :name => '2000 Packet', :size => 2000, :amount => 750, :classic => 1},
		{ :name => '5000 Packet', :size => 5000, :amount => 1750, :classic => 1},
		{ :name => '10000 Packet', :size => 10000, :amount => 3000, :classic => 1}
		])

	# -----------------------------         V2 asset packets

  	Itil::AssetPlan.seed_many(:name,[
		{ :name => 'Upto 250 Packet', :size => 250, :amount => 25},
		{ :name => 'Upto 500 Packet', :size => 500, :amount => 50},
		{ :name => 'Upto 750 Packet', :size => 750, :amount => 100},
		{ :name => 'Upto 1000 Packet', :size => 1000, :amount => 150},
		{ :name => 'Upto 2500 Packet', :size => 2500, :amount => 250},
		{ :name => 'Upto 5000 Packet', :size => 5000, :amount => 500},
		{ :name => 'Upto 10000 Packet', :size => 10000, :amount => 650},
		{ :name => 'Upto 20000 Packet', :size => 20000, :amount => 1000},
		{ :name => 'Unlimited Packet', :size => nil, :amount => 1500}
		])

	# -----------------------------         V3 asset packets
  	Itil::AssetPlan.seed_many(:name,[
        { :name => '500 Packet V3', :size => 500, :amount => 75, :classic => nil},
				{ :name => 'Unlimited Packet V3', :size => nil, :amount => 1500, :classic => nil}
    ])
end