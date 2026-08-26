class Theme::SupportRtlController < Theme::SupportController

	# Cache key for helpdesk file detecting change in file updated time
	THEME_URL = "#{Rails.root}/public/src/rtl/portal/portal_rtl.scss"
	THEME_VERSION = Portal::APP_CACHE_VERSION
	private

		def theme_load_path
			@theme_load_path ||= "#{Rails.root}/public/src/rtl/portal"
		end
end