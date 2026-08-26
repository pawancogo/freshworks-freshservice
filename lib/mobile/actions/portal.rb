module Mobile::Actions::Portal
	def to_mob_json
    options = {
      :only => [ :name, :preferences ],
      :methods => [ :logo_url, :fav_icon_url ]
    }
    as_json options
  end

  def portal_requester_search
    config_enabled?(:portal_requester_search)
  end
end