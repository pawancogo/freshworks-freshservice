class Portal::Page < ApplicationRecord
	self.table_name =  :portal_pages
  self.primary_key = :id

	
	include MemcacheKeys
	include ::SupportPortalCacheUpdation
	belongs_to_account
	belongs_to :template	

	scope :pages, -> { where(Account.current.support_v2_enabled? ? 'page_type >= 600' : 'page_type < 600') }

	validates_uniqueness_of :page_type, :scope => [:template_id]	

	after_commit :clear_cache
  
	#!PORTALCSS Need to move these constances to lib

  V2_PAGE_TYPES = [
    # General pages
    [:portal_home,          600,  'public/hbs-templates/support_v2/pages/home.hbs', 'support_home_path'],
    [:user_signup,          601,  'public/hbs-templates/support_v2/pages/signup.hbs', 'support_signup_path'],
    [:user_login,           603,  'public/hbs-templates/support_v2/pages/login.hbs', 'support_login_path'],
    [:profile_edit,         604,  'public/hbs-templates/support_v2/pages/profile_edit.hbs', 'edit_support_profile_path'],
    [:search_layout,        610,  'public/hbs-templates/support_v2/pages/search.hbs', 'support_search_path'],
    [:search_result,        611,  'public/hbs-templates/support_v2/pages/search_results.hbs', 'support_search_path'],

    # TODO: activations/new.portal to be replaced by .hbs template, once activations.hbs dev is done
    [:activation_form,      613,  'activations/new.portal'],

    # Solution pages
    [:solution_home,        620,   'public/hbs-templates/support_v2/pages/solutions_home.hbs', 'support_solutions_path'],
    [:solution_category,    621,   'public/hbs-templates/support_v2/pages/solutions_folder_list.hbs', 'support_solutions_path'],
    [:article_list,         622,   'public/hbs-templates/support_v2/pages/articles_list.hbs', 'support_solutions_folder_path', 'public_folders'],
    [:article_view,         623,   'public/hbs-templates/support_v2/pages/article_view.hbs', 'support_solutions_article_path', 'published_primary_articles'],

    # ITIL PAGE TYPES
    [:announcements_home,   630,  'public/hbs-templates/support_v2/pages/announcements_list.hbs', 'support_announcements_path'],
    [:announcement_view,    631,  'public/hbs-templates/support_v2/pages/announcement_detail.hbs', 'support_announcement_path', 'itil_announcements'],

    # Pending Approvals
    [:pending_approvals,    640, 'public/hbs-templates/support_v2/pages/approval_list.hbs', 'pending_support_approvals_path'],

    # Service Catalog
    [:catalog_items,        650,  'support/catalog/items/index.portal', 'support_catalog_items_path'],
    [:catalog_item,         651,  'support/catalog/items/show.portal', 'support_catalog_item_path'],
    [:purchase_order,       652,  'support/catalog/items/purchase_order.html.erb', 'purchase_order_support_catalog_item_path'],

    # Ticket pages
    [:submit_ticket,        660,  'public/hbs-templates/support_v2/pages/ticket_new.hbs', 'new_support_ticket_path'],
    [:ticket_list,          661,  'public/hbs-templates/support_v2/pages/ticket_list.hbs', 'support_tickets_path'],
    [:ticket_view,          662,  'public/hbs-templates/support_v2/pages/ticket_show.hbs', 'support_ticket_path', 'tickets']
  ]

	# Editable pages of the portal
	# Page id keys are added [2] as part of the array obj. itself 
	# so that it can be uniq even if the obj gets reorganized at a later period
	PAGE_TYPES = { v1: [
		# General pages
		[:portal_home,        	1,  "support/home/index.portal", "support_home_path"],    
		[:user_signup,        	2,  "support/signups/new.portal", "support_signup_path"],
		[:user_login,         	3,  "support/login/new.portal", "support_login_path"],
		[:profile_edit,       	4,  "support/profiles/edit.html.erb", "edit_support_profile_path"],
		[:search,    		  	5,  "support/search/show.portal", "support_search_path"],

		# Solution pages
		[:solution_home,      	6,   "support/solutions/index.portal", "support_solutions_path"],
		[:solution_category,    18,  "support/solutions/show.portal", "support_solutions_path"],
		[:article_list,       	7,   "support/solutions/folders/show.portal", 
			"support_solutions_folder_path", "public_folders"],
		[:article_view,       	8,   "support/solutions/articles/show.portal", 
			"support_solutions_article_path", "published_primary_articles"],

		# ITIL PAGE TYPES

		[:announcements_home,   50,  "support/announcements/index.portal", "support_announcements_path"],
		[:announcement_view,    51,  "support/announcements/show.portal", "support_announcement_path", "itil_announcements"],
		#Pending Approvals
		[:pending_approvals, 52, "support/approvals/pending.portal", "pending_support_approvals_path"],
		
    [:catalog_items,    102,  "support/catalog/items/index.portal", "support_catalog_items_path"],
    [:catalog_item,     103,  "support/catalog/items/show.portal", "support_catalog_item_path"],
    [:purchase_order,     104,  "support/catalog/items/purchase_order.html.erb", "purchase_order_support_catalog_item_path"],
		
		# Ticket pages
		[:submit_ticket,      	13,  "support/tickets/new.portal", "new_support_ticket_path"],
		[:ticket_list,        	14,  "support/tickets/index.portal", "support_tickets_path"],
		[:ticket_view,        	15,  "support/tickets/show.portal", 
			"support_ticket_path", "tickets"],

		# Password reset with perishable token
		[:password_reset,       16,  "password_resets/edit.portal"],
		[:activation_form,      17,  "activations/new.portal"],
		
		#Employee onboarding
		[:employee_onboarding, 					200, 	"support/employee_onboarding/index.portal", "support_employee_onboarding_index_path"	],
		[:employee_onboarding_new,			201,	"support/employee_onboarding/new.portal", 	"new_support_employee_onboarding_path"		],
		[:employee_onboarding_view,			202,	"support/employee_onboarding/show.portal", 	"support_employee_onboarding_path"				],
		[:employee_onboarding_tkt_view,	203,	"support/employee_onboarding/onboarding_ticket_show.portal", 	"support_ticket_path"		],

    [:offboarding, 					500, 	"support/offboarding/index.portal", "support_offboarding_index_path"],
    [:offboarding_new,      501, "support/offboarding/new.portal", 	"new_support_offboarding_path"],
    [:offboarding_view,			502,	"support/offboarding/show.portal", 	"support_offboarding_path"],

		#Change Screens
		[:change_list, 					300, 	"support/changes/index.portal", "support_changes_path"	],
		[:change_view, 					301, 	"support/changes/show.portal", "support_change_path"	],
		[:change_create, 				302, 	"support/changes/new.portal", "new_support_change_path"	]
		
		], v2: V2_PAGE_TYPES }

  # Helper constants for access of PAGE_TYPES
  PAGE_TYPE_OPTIONS = PAGE_TYPES.each_with_object({}) do |(version, page_types), output|
    output[version] =  page_types.collect { |i| [i[0], i[1]] }
  end

  PAGE_TYPE_TOKEN_BY_KEY = PAGE_TYPES.each_with_object({}) do |(version, page_types), output|
    output[version] =  Hash[page_types.map { |i| [i[1], i[0]] }]
  end

  PAGE_TYPE_KEY_BY_TOKEN 	= PAGE_TYPES.each_with_object({}) do |(version, page_types), output|
    output[version] =  Hash[page_types.map { |i| [i[0], i[1]] }]
  end

  PAGE_FILE_BY_TOKEN = PAGE_TYPES.each_with_object({}) do |(version, page_types), output|
    output[version] =  Hash[page_types.map { |i| [i[0], i[2]] }]
  end

  PAGE_REDIRECT_ACTION_BY_TOKEN = PAGE_TYPES.each_with_object({}) do |(version, page_types), output|
    output[version] =  Hash[page_types.map { |i| [i[0], i[3]] }]
  end

  PAGE_MODEL_ACTION_BY_TOKEN = PAGE_TYPES.each_with_object({}) do |(version, page_types), output|
    output[version] =  Hash[page_types.map { |i| [i[0], i[4]] }]
  end

  V2_SHORT_FILE_BY_TOKEN = Hash[PAGE_TYPES[:v2].map { |i| [i[0], i[2].split('/').last.split('.').first] }] # To revisit

  # for :support_v2 (accesibility portal)
  V2_PAGE_GROUPS = [
    { general: [:portal_home, :user_signup, :user_login] },
    { search: [:search_layout, :search_result] },
    { solutions: [:solution_home, :article_list, :article_view, :solution_category] },
    { tickets: [:submit_ticket, :ticket_list, :ticket_view] },
    { announcements: [:announcements_home, :announcement_view ] },
    { approvals: [:pending_approvals] }
  ]

  # Manually organizing them as groups to avoid direct db save dependency
  PAGE_GROUPS = {
    v1: [ { general: [:portal_home, :user_signup, :user_login, :search] },
          { solutions: [:solution_home, :article_list, :article_view, :solution_category] },
          { tickets: [:submit_ticket, :ticket_list, :ticket_view] },
          { announcements: [:announcements_home, :announcement_view ] },
          { approvals: [:pending_approvals]} ],
    v2: V2_PAGE_GROUPS
  }

	# Restricted pages from editing
	# Hiding customization for profile_edit, ticket_list, ticket_view and password_reset
	RESTRICTED_PAGES = [:profile_edit, :password_reset, :activation_form]

  # TODO: All the constants can be moved to nested formats later Ex: PAGE_GROUPS[:version]
  class << self
    def version
      Account.current.support_v2_enabled? ? :v2 : :v1
    end

    def page_groups
      PAGE_GROUPS[version]
    end

    def page_key_by_token
      PAGE_TYPE_KEY_BY_TOKEN[version]
    end

    def page_token_by_key
      PAGE_TYPE_TOKEN_BY_KEY[version]
    end

    def page_file_by_token
      PAGE_FILE_BY_TOKEN[version]
    end

    def page_type_options
      PAGE_TYPE_OPTIONS[version]
    end

    def page_redirects
      PAGE_REDIRECT_ACTION_BY_TOKEN[version].with_indifferent_access
    end

    def page_model_action
      PAGE_MODEL_ACTION_BY_TOKEN[version].with_indifferent_access
    end
  end

	def token
		Portal::Page.page_token_by_key[page_type]
	end

	def default_page
		Portal::Page.page_file_by_token[token]
	end

	def to_param
    	page_type
  	end 

	def to_liquid
	  @page_drop ||= PageDrop.new self
	end

	private
	  def clear_cache
	  	self.template.clear_cache_for_type(self.page_type)
	  end

end
