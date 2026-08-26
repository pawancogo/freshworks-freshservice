class Theme::HelpdeskController < ThemeController
  caches_action :index, cache_path: :cache_key, expires_in: 2.months.to_i, if: :render_from_cache?

    # Cache key for helpdesk file detecting change in file updated time
	THEME_URL = "#{Rails.root}/public/src/helpdesk-theme.scss"
	THEME_VERSION = "22"

	# Precautionary settings override
	THEME_ALLOWED_OPTS	= %w( bg_color header_color tab_color modern_tab_color )

	private

		def scoper
			current_portal
		end

end
