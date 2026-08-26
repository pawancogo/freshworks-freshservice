module Subscription::Events::Constants

	SUBCRIPTION_INFO  = { subscription_plan_id: :subscription_plan_id, renewal_period: :renewal_period, total_agents: :agent_limit, free_agents: :free_agents }

	CODES             = { free: 100, paid: 150, free_to_paid: 200, upgrades: 250, downgrades: 450, deleted: 0 }

	ADDITIVE_VALUES   = { :agent_change => 1, :plan_change => 3, :period_change => 5, 
												:no_change => 0 }     

	UPGRADES          = { :agents => 251, :plan => 253, :period => 255, :agents_plan => 254, 
												:agents_period => 256, :plan_period => 258, :all => 259 }

	DOWNGRADES        = { :agents => 451, :plan => 453, :period => 455, :agents_plan => 454, 
												:agents_period => 456, :plan_period => 458, :all => 459 }

	METRICS           = { :cmrr => (100..449).to_a, :upgrades => (250..449).to_a, 
												:downgrades => (450..649).to_a }

	REVENUE_TYPES     = { :new => 0, :existing => 1 }	

	STATES            = { :trial => "trial", :free => "free", :active => "active" }			

	EVENTS 			  = { paid: 150, free_to_paid: 200, deleted: 0 }

	SUBSCRIPTION_EVENTS = [ [:free, 'Free Customers'],
							[:paid, 'New Revenue'],
							[:free_to_paid, 'Free to Paid'] ]

	SUBSCRIPTION_DELETED_EVENT = [ [:deleted, 'Deleted Customers'] ]

	 SUBSCRIPTION_UPGRADES = [ [:agents, 'Added Agents' ], [:plan, 'Upgraded Plan' ],
								[:period, 'Upgraded Period'], [:agents_plan, 'Added agents & Upgraded Plan'],
								[:plan_period, 'Upgraded Plan & Period'],
								[:agents_period, 'Added agents & Upgraded Period'],
								[:all, 'Added agents, Upgraded Plan & Period' ] ]

	SUBSCRIPTION_DOWNGRADES = [ [:agents, 'Removed Agents'], [:plan, 'Downgraded Plan' ],
								[:period, 'Downgraded Period'], [:agents_plan, 'Removed agents & Downgraded Plan'],
								[:plan_period, 'Downgraded Plan & Period'],
								[:agents_period, 'Removed agents & Downgraded Period'],
								[:all, 'Removed agents, Downgraded Plan & Period' ] ]
end