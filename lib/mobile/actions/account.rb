module Mobile::Actions::Account


	JSON_INCLUDE = {
    :main_portal => {
      :only => [ :name, :preferences ],
      :methods => [ :logo_url, :fav_icon_url ]
    },
    :subscription => {
      :methods => [:is_paid_account]
    }
  }

  CONFIG_JSON_INCLUDE = {
      only: [:id],
      include: { portals: { only: [:id, :name, :portal_url], methods: [:portal_requester_search] } },
      methods: [:plan_name, :portal_name, :full_domain, :timesheets_feature, :service_catalog_feature, :portal_requester_search, :solution_folder_hierarchy_allowed,
        :asset_feature, :currency_symbol, :itil_modules_feature, :hybrid_view, :analytics_enabled, :date_format, :msp_enabled, :temp_features]
  }

	def to_mob_json(deep=false)
    json_include = JSON_INCLUDE
    options = {
      :only => [:name],
    }
    if deep
    	json_include.merge!({
		    :canned_responses => {
		      :methods => [ :my_canned_responses ],
		      :only => [ :title, :id ]
		    },
		    :scn_automations =>{
		      :only => [ :id, :name ]
		    }
		  })
      options.merge!({
        :methods => [ :reply_emails, :bcc_email ],
      })
    end
    options[:include] = json_include;
    as_json options
  end

  def as_config_json
    as_json(CONFIG_JSON_INCLUDE)
  end

  def msp_enabled
    msp_enabled?
  end

  def timesheets_feature
    features?(:timesheets)
  end

  def service_catalog_feature
    features_included?(:service_catalog)
  end

  def portal_requester_search
    features_included?(:portal_requester_search)
  end

  def asset_feature
    features_included?(:cmdb)
  end

  def solution_folder_hierarchy_allowed
    features_included?(:solution_folder_hierarchy) && support_v2_flag?
  end

  def itil_modules_feature
    features_included?(:itil_modules)
  end

  def hybrid_view
    hybrid_view?
  end

  def date_format
    account_additional_settings_from_cache.date_format
  end

  def analytics_enabled
    is_analytics_enabled?
  end

  def temp_features
    current_account.account_additional_settings_from_cache.flags
  end
end
