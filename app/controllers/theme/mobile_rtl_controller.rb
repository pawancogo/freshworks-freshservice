class Theme::MobileRtlController < Theme::SupportRtlController
	
	THEME_ALLOWED_OPTS = %w( 	bg_color header_color tab_color tab_hover_color
								help_center_color footer_color btn_background btn_primary_background 
								baseFont baseFontFamily headingsFontFamily textColor headingsFont 
								headingsColor linkColor linkColorHover inputFocusRingColor nonResponsive isHybrid )

end