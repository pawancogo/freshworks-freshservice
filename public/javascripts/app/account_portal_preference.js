var colorPickerUtils = {
   confirmMsg: I18n.t("js_translations.railnav.nav_color_msg"),
	sideNavRedirection: false, // restricts multi-highlight of side nav bar when redirecting without save
	changeColorLoggedInPortal: true,
	currentlyAppliedColor: null, // tracks the color currently applied to LNB
	initialThemeId: null, // tracks the initial theme ID for unsaved change detection
	// When true, DEW live preview sets only --frsh-lnb-* on .top_nav_bg (applyLnbCssVariables) and skips
	// the legacy jQuery .css() blocks below (marked LNB_LEGACY_INLINE_PREVIEW). Set false until markup/CSS consumes vars.
	lnbPreviewUseCssVarsOnly: true
};
var logoUtils = {};

// Default color constants
var DEFAULT_COLOR = window.BrandColorUtils ? window.BrandColorUtils.DEFAULT_DEW_COLOR : '#2362D9';

logoUtils.formSubmitOnLogoChange = function(){
	var form = jQuery("#edit_form");
	if ( form.valid() ) {
		jQuery("#favicon_option").val("update_favicon");
		form.submit();
	}
};

//to convert selected code to RGBA string
colorPickerUtils.toRgba = function (tab_ctxt_color, alpha) {
	if (tab_ctxt_color === 'white') {
		return "rgba(255,255,255," + alpha + ")";
	}
	return "rgba(0,0,0," + alpha + ")";
}

//to convert hue saturation lightness string
colorPickerUtils.toHsl = function (h, s, l) {
	return "hsl(" + h + "," + s + "%," + l + "%)";
}

colorPickerUtils.getColorPicker = function () {
	return jQuery("#picker");
}

// --- Live preview: CSS variables for React/Modern LNB ---
// Same source values as inline styles in sideNavbarRebranding:
//   --frsh-lnb-text       → moreBtnHoverHighlight (default <a> color: toRgba(tab_ctxt, 0.7); see listItem mouseleave)
//   --frsh-lnb-hover-bg   → moreBtnHoverBackground (hover bg: toRgba(tab_ctxt, 0.2); listItem.hover / ulChildli.hover)
//   --frsh-lnb-hover-text → moreHoverTextHighlight (hover color: solid white/black; same handlers)
// Icons on hover use moreHoverTextHighlight on stroke/fill in those handlers; default uses moreBtnHoverHighlight.

// Apply/remove LNB CSS variables (used by React + SCSS) for live preview.
colorPickerUtils.applyLnbCssVariables = function(options) {
	var topNav = jQuery(".top_nav_bg");
	if (!topNav.length) return;

	var removeVars = function(el) {
		el.style.removeProperty('--frsh-lnb-bg');
		el.style.removeProperty('--frsh-lnb-focus-ring');
		el.style.removeProperty('--frsh-lnb-text');
		el.style.removeProperty('--frsh-lnb-hover-bg');
		el.style.removeProperty('--frsh-lnb-hover-text');
		el.style.removeProperty('--frsh-lnb-border');
		el.style.removeProperty('--frsh-lnb-scrolled-divider');
		el.style.removeProperty('--frsh-lnb-open-bg');
		el.style.removeProperty('--frsh-lnb-active-bg');
		el.style.removeProperty('--frsh-lnb-active-text');
		el.style.removeProperty('--frsh-lnb-active-item-text');
	};

	if (!options || !options.enabled) {
		topNav.each(function () { removeVars(this); });
		return;
	}

	var setVar = function(el, name, value) {
		if (value === null || value === undefined || value === '') return;
		el.style.setProperty(name, value);
	};

	topNav.each(function () {
		setVar(this, '--frsh-lnb-bg', options.bg);
		setVar(this, '--frsh-lnb-focus-ring', options.focusRing);
		setVar(this, '--frsh-lnb-text', options.text);
		setVar(this, '--frsh-lnb-hover-bg', options.hoverBg);
		setVar(this, '--frsh-lnb-hover-text', options.hoverText);
		setVar(this, '--frsh-lnb-border', options.border);
		setVar(this, '--frsh-lnb-scrolled-divider', options.scrolledDivider);
		setVar(this, '--frsh-lnb-open-bg', options.openBg);
		setVar(this, '--frsh-lnb-active-bg', options.activeBg);
		setVar(this, '--frsh-lnb-active-text', options.activeText);
		setVar(this, '--frsh-lnb-active-item-text', options.activeItemText);
	});
}

//apply the choosen color to nav bar 
colorPickerUtils.navbarTrigger = function (oldColor, dew) {	
	var overrideAccessibleColor = jQuery("body").hasClass("override-accessible-color");
	var colPickValue = oldColor ? oldColor : dew ? dew : jQuery("#dewTabColor").val();
	var dewTabColorEl = jQuery("#dewTabColor")[0];
	var savedColor = jQuery("#dewTabColor").prop("defaultValue") || (dewTabColorEl ? dewTabColorEl.getAttribute("value") : null);
	if (colPickValue && colPickValue.startsWith('#')) {
		colPickValue = colPickValue.substring(1);
	}
	if(colPickValue) {
		var colorWithHash = '#' + colPickValue;
		// Trigger sideNavbarRebranding only if the color is different from currently applied color
		// This ensures it triggers when switching colors, even if switching back to a previously saved color
		if ((colorPickerUtils.currentlyAppliedColor !== colorWithHash) || (savedColor !== colorWithHash) ) {
			this.sideNavbarRebranding(colorWithHash, overrideAccessibleColor);
			colorPickerUtils.currentlyAppliedColor = colorWithHash;
			if (overrideAccessibleColor) {
				this.topNavbarRebranding(colorWithHash);
			}
		}
		if (jQuery(".top_nav_bg.expanded").length > 0) {
			colorPickerUtils.expandedNavbarRebranding(colPickValue, overrideAccessibleColor);
		}
	}
}

colorPickerUtils.sideNavbarRebranding = function (selectedColor, overrideDewColor) {
	// colorPickerUtils.setNavbarColor(selectedColor);
	if (overrideDewColor) {
		var tab_color = selectedColor.toUpperCase();
		var pickedContainer = jQuery(".pickedColor");
		pickedContainer.css('background-color', tab_color);
		
		if(!colorPickerUtils.changeColorLoggedInPortal) {
			return;
		}
		var colorComponent = colorPickerUtils.calculateLightComponent(tab_color);
		var tab_ctxt_color = colorComponent.tab_ctxt_color;
		var moreBtnHoverBackground = colorComponent.moreBtnHoverBackground;
		var moreBtnHoverHighlight = colorComponent.moreBtnHoverHighlight;
		var moreHoverTextHighlight = colorComponent.moreHoverTextHighlight;
		var tab_bg_color = colorPickerUtils.toRgba(tab_ctxt_color, 0.9);
	} else {
		var tab_color = '';
		var tab_ctxt_color = '';
		var moreBtnHoverBackground = '';
		var moreBtnHoverHighlight = '';
		var moreHoverTextHighlight = '';
		var tab_bg_color = '';
	}

	// Update CSS variables on `.top_nav_bg` so React + SCSS match live preview. Uses the same
	// HSL lightness adjustment as expanded nav `tab_nav_bg` (see expandedNavbarRebranding): negative
	// deltaL darkens, positive lightens — aligned with SCSS darken()/lighten() on L. adjustTabColorLightness
	// is defined in initColorPicker; if missing, vars fall back to compiled CSS.
	var lnbDerived = {};
	if (overrideDewColor && typeof colorPickerUtils.adjustTabColorLightness === 'function') {
		lnbDerived.border = colorPickerUtils.adjustTabColorLightness(tab_color, -75);
		lnbDerived.scrolledDivider = colorPickerUtils.adjustTabColorLightness(tab_color, 3);
		lnbDerived.openBg = colorPickerUtils.adjustTabColorLightness(tab_color, -8);
		lnbDerived.activeText = colorPickerUtils.adjustTabColorLightness(tab_color, -8);
		var ctxtHex = tab_ctxt_color === 'white' ? '#FFFFFF' : '#000000';
		lnbDerived.activeItemText = colorPickerUtils.adjustTabColorLightness(ctxtHex, -8);
	}

	colorPickerUtils.applyLnbCssVariables({
		enabled: overrideDewColor,
		bg: tab_color,
		focusRing: tab_ctxt_color, // 'white' or 'black' (matches existing logic)
		text: moreBtnHoverHighlight,
		hoverBg: moreBtnHoverBackground,
		hoverText: moreHoverTextHighlight,
		border: lnbDerived.border || '',
		scrolledDivider: lnbDerived.scrolledDivider || '',
		// Collapsed: matches SCSS darken(8%). Expanded: overwritten in expandedNavbarRebranding.
		openBg: lnbDerived.openBg || '',
		activeBg: tab_bg_color, // rgba(...)
		activeText: lnbDerived.activeText || '',
		activeItemText: lnbDerived.activeItemText || ''
	});

	if (colorPickerUtils.lnbPreviewUseCssVarsOnly && overrideDewColor) {
		return;
	}

	// LNB_LEGACY_INLINE_PREVIEW — remove this block once .top_nav_bg / header-tabs styling uses --frsh-lnb-* only.
	var topNav = jQuery(".top_nav_bg");
	var nav = topNav.find("nav");
	var wrapper = topNav.find(".wrapper-shadow");
	var newNavLi = nav.find(".new_nav_li").not("#tickets-menu-with-kanban-in-expanded-view");
	var headerTab = jQuery(".top_nav_bg ul.header-tabs"); // Do not remove the commented code it is for readability
	var listItemActive = headerTab.children("li.active"); // jQuery(".top_nav_bg ul.header-tabs").children("li.active")
	var listItemActiveChildAnchor = listItemActive.children("a"); //jQuery(".top_nav_bg ul.header-tabs").children("li.active").children("a")
	var listItem = headerTab.children("li"); // jQuery(".top_nav_bg ul.header-tabs").children("li")
	var unorderedList = listItem.find("ul"); // jQuery(".top_nav_bg ul.header-tabs").children("li").find("ul")
	var ulChildli = unorderedList.children("li"); // jQuery(".top_nav_bg ul.header-tabs").children("li").find("ul").children("li")
	var liChildAnchor = ulChildli.children("a"); // jQuery(".top_nav_bg ul.header-tabs").children("li").find("ul").children("li").children("a")
	var moreBtn = jQuery("#moreBtn");
	topNav.css('background-color', tab_color);
	topNav.find(".logo_text").css("cssText", "color: " + moreBtnHoverHighlight + " !important");
	newNavLi.css("cssText", "background-color: " + "" + " !important;");
	
	// Style nav-sub text color inside new-nav-li dropdown menus
	newNavLi.find(".dropdown-menu .nav-sub").css("cssText", "color: " + moreBtnHoverHighlight + " !important;");
	wrapper.css("cssText", "background-color: " + tab_color + " !important;");
	var styleId = 'layout-left-after-style';
	var styleTag = document.getElementById(styleId);
	// Style .layout-left::after pseudo-element (jQuery can't select pseudo-elements, use style tag)
	if (overrideDewColor && tab_color) {
		if (!styleTag) {
			styleTag = document.createElement('style');
			styleTag.id = styleId;
			document.head.appendChild(styleTag);
		}
		styleTag.textContent = '.layout-left::after { background-color: ' + tab_color + ' !important; }';
	} else {
		if (styleTag) {
			styleTag.remove();
		}
	}

	newNavLi.on("click", function () {
		jQuery(this).css("cssText", "background-color: " + "" + " !important;");
		jQuery(this).children(".dropdown-menu").css("cssText", "background-color: " + tab_color + " !important;" + "color: " + tab_ctxt_color + " !important;");
		jQuery(this).children(".dropdown-menu").find("a").css("cssText", "background-color: " + tab_color + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
		jQuery(this).children(".dropdown-menu").find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
		jQuery(this).children(".dropdown-menu").find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
		jQuery(this).children(".dropdown-menu").find(".nav-sub").css("cssText", "color: " + moreBtnHoverHighlight + " !important;");
	});

	
	ulChildli.children("a").find('.more-menu-title').css("cssText", "color: " + moreBtnHoverHighlight + " !important");
	
	ulChildli.children("a").find('.ficon-arrow-right').css("cssText", "color: " + moreBtnHoverHighlight + " !important");

	listItem.children("a").css("cssText", "background-color: " + "transparent" + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
	listItem.children("a").find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
	listItem.children("a").find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");

	listItem.find(".ficon-more").css("cssText", "color: " + moreBtnHoverHighlight + " !important");

	if(!colorPickerUtils.sideNavRedirection){
		moreBtn.find("a").css("cssText", "background-color: " + tab_bg_color + " !important;" + "color: " + tab_color + " !important;");
		moreBtn.find(".nav-icons-fill").css("cssText", "fill: " + tab_color + " !important;");
		moreBtn.find(".nav-icons-stroke").css("cssText", "stroke: " + tab_color + " !important;");
	}
	moreBtn.hover(function () {
		jQuery(this).children("a").css("cssText", "background-color: " + moreBtnHoverBackground + " !important;" + "color: " + moreHoverTextHighlight + " !important;");
	}, function () {
		if(!colorPickerUtils.sideNavRedirection) {
			jQuery(this).children("a").css("cssText", "background-color: " + tab_bg_color + " !important;" + "color: " + tab_color + " !important;");
		}
	});

	listItem.hover(function () {
		if (jQuery(this)[0] !== moreBtn[0]) {
			jQuery(this).children("a").css("cssText", "background-color: " + moreBtnHoverBackground + " !important;" + "color: " + moreHoverTextHighlight + " !important;" );
			jQuery(this).children("a").find(".nav-icons-fill").css("cssText", "fill: " + moreHoverTextHighlight + " !important;" );
			jQuery(this).children("a").find(".nav-icons-stroke").css("cssText", "stroke: " + moreHoverTextHighlight + " !important;" );
			jQuery(this).children("a").find("span.ficon-more").css("cssText", "color: " + moreBtnHoverHighlight + " !important;" );
			if (moreBtn.hasClass("hide") && !colorPickerUtils.sideNavRedirection) {
				listItemActiveChildAnchor.css("cssText", "background-color: " + tab_bg_color + " !important;" + "color: " + tab_color + " !important;" );
				listItemActiveChildAnchor.find(".nav-icons-fill").css("cssText", "fill: " + tab_color + " !important;" );
				listItemActiveChildAnchor.find(".nav-icons-stroke").css("cssText", "stroke: " + tab_color + " !important;" );
			}
		}
	}, function () {
		if (jQuery(this)[0] !== moreBtn[0]) {
			jQuery(this).children("a").css("cssText", "background-color: " + "transparent" + " !important;" + "color: " + moreBtnHoverHighlight + " !important;" );
			jQuery(this).children("a").find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;" );
			jQuery(this).children("a").find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;" );
			if (moreBtn.hasClass("hide") && !colorPickerUtils.sideNavRedirection) {
				listItemActiveChildAnchor.css("cssText", "background-color: " + tab_bg_color + " !important;" + "color: " + tab_color  + " !important;" );
				listItemActiveChildAnchor.find(".nav-icons-fill").css("cssText", "fill: " + tab_color + " !important;" );
				listItemActiveChildAnchor.find(".nav-icons-stroke").css("cssText", "stroke: " + tab_color + " !important;" );
			}
		}
	});

	unorderedList.css({ "background-color": tab_color, "color": moreHoverTextHighlight });
	unorderedList.children("li.active").children("a").css("cssText", "background-color: " + "transparent" + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
	unorderedList.children("li.active").children("a").find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
	unorderedList.children("li.active").children("a").find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
	liChildAnchor.css("cssText", "background-color: " + tab_color + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
	liChildAnchor.find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
	liChildAnchor.find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");

	ulChildli.hover(function () {
		jQuery(this).children("a").css("cssText", "background-color: " + moreBtnHoverBackground + " !important;" + "color: " + moreHoverTextHighlight + " !important;");
		jQuery(this).children("a").find(".nav-icons-stroke").css("cssText", "stroke: " + moreHoverTextHighlight + " !important;");
		jQuery(this).children("a").find(".nav-icons-fill").css("cssText", "fill: " + moreHoverTextHighlight + " !important;");
		jQuery(this).children("a").children(".more-menu-title").css("cssText", "color: " + moreHoverTextHighlight + " !important");
	}, function () {
		jQuery(this).children("a").css("cssText", "background-color: " + tab_color + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
		jQuery(this).children("a").find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
		jQuery(this).children("a").find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
		jQuery(this).children("a").children(".more-menu-title").css("cssText", "color: " + moreBtnHoverHighlight + " !important");
	});

	jQuery("#tickets-menu-with-kanban-in-expanded-view li").hover(function () {
		jQuery(this).find("a .sub").css("cssText", "color: " + moreHoverTextHighlight + " !important");
	}, function () {
		jQuery(this).find("a .sub").css("cssText", "color: " + moreBtnHoverHighlight + " !important");
	});
	
	// all other anchor tag
	listItem.find(".new_nav_li.hover-cls").children("a").css("cssText", "background-color: " + moreBtnHoverBackground + " !important;" + "color: " + moreHoverTextHighlight + " !important;");
	listItem.find(".new_nav_li.hover-cls").children("a").find(".nav-icons-stroke").css("cssText", "stroke: " + moreHoverTextHighlight + " !important;");
	listItem.find(".new_nav_li.hover-cls").children("a").find(".nav-icons-fill").css("cssText", "fill: " + moreHoverTextHighlight + " !important;");
	listItem.find("#moreBtn").children("a.more-hover").css("cssText", "background-color: " + moreBtnHoverBackground + " !important;" + "color: " + moreHoverTextHighlight + " !important;");

	// all external active tag
	if (moreBtn.hasClass("hide") && !colorPickerUtils.sideNavRedirection) {
		listItemActiveChildAnchor.css("cssText", "background-color: " + tab_bg_color + " !important;" + "color: " + tab_color + " !important;");
		listItemActiveChildAnchor.find(".nav-icons-fill").css("cssText", "fill: " + tab_color + " !important;");
		listItemActiveChildAnchor.find(".nav-icons-stroke").css("cssText", "stroke: " + tab_color + " !important;");
		listItemActiveChildAnchor.children("span.ficon-more").css("cssText", "color: " + moreBtnHoverHighlight + " !important");
	}
	// end LNB_LEGACY_INLINE_PREVIEW (sideNavbarRebranding)
}

colorPickerUtils.topNavbarRebranding = function (selectedColor) {
	var tab_color = selectedColor.toUpperCase();
	if(!colorPickerUtils.changeColorLoggedInPortal) {
		return;
	}
	var colorComponent = colorPickerUtils.calculateLightComponent(tab_color);
	var tab_ctxt_color = colorComponent.tab_ctxt_color;
	var moreBtnHoverHighlight = colorComponent.moreBtnHoverHighlight;
	var moreHoverTextHighlight = colorComponent.moreHoverTextHighlight;
	jQuery("#header-top-bar").css("cssText", "background-color: " + tab_color + " !important;");
	jQuery("#header-top-bar .wrapper-shadow").css("cssText", "background-color: " + tab_color + " !important;");
	
	// Style breadcrumbs and top nav icons
	colorPickerUtils.styleBreadcrumbs(moreBtnHoverHighlight, moreHoverTextHighlight);
	colorPickerUtils.styleTopNavIcons(moreBtnHoverHighlight);

	jQuery(".personalised-onboarding-enabled").css("cssText", "background-color: " + tab_color + " !important;");
}

// Restore breadcrumb styles to previous/default
colorPickerUtils.restoreBreadcrumbStyles = function() {
	if(!colorPickerUtils.changeColorLoggedInPortal) {
		return;
	}
	
	var headerTopBar = jQuery("#header-top-bar");
	var headerPageTitleContainer = jQuery("#header-page-title-container");
	var containers = headerTopBar.add(headerPageTitleContainer);
	
	if (!containers.length) return;
	
	// Clear all breadcrumb-related inline styles
	containers.find(".breadcrumb, .breadcrumbs_header, .breadcrumb-item, .header-opt-menu, .breadcrumb-title, .ember-breadcrumbs, .ember-breadcrumb").css("cssText", "");
	containers.find(".breadcrumb a, .breadcrumbs_header a, .breadcrumb-item a, .header-opt-menu a, .breadcrumb-title a, .ember-breadcrumbs a, .ember-breadcrumbs .ember-breadcrumb, .ember-breadcrumbs .breadcrumb-item, .ember-breadcrumbs button").css("cssText", "");
	containers.find(".breadcrumb span, .breadcrumbs_header span, .breadcrumb-item span, .header-opt-menu span, .breadcrumb-title span").css("cssText", "");
	containers.find(".header_title, .header_title a, .header_title span").css("cssText", "");
	containers.find(".ficon, .ficon-arrow-right, .chevron-right, .delimiter").css("cssText", "");
	containers.find("svg").css("cssText", "");
	containers.find("svg path, svg circle").css("cssText", "");
	
	// Remove injected style tags for ::before pseudo-elements
	jQuery('style[id^="icon-before-style-"]').remove();
	
	// Remove injected style tags for ::before pseudo-elements
	jQuery('#ficon-arrow-right-before-style').remove();
}

// Restore top nav to previous/default styles
colorPickerUtils.restoreTopNavStyles = function() {
	if(!colorPickerUtils.changeColorLoggedInPortal) {
		return;
	}
	
	// Remove inline styles from header-top-bar elements
	jQuery("#header-top-bar").css("cssText", "");
	jQuery("#header-top-bar .wrapper-shadow").css("cssText", "");
	jQuery(".personalised-onboarding-enabled").css("cssText", "");
	
	// Clear top nav icon styles
	var iconContainers = ["#my_work_icon", "#quick_help_container", "#user_notify_header", "#marketplace-apps-icon"];
	iconContainers.forEach(function(selector) {
		var container = jQuery(selector);
		if (container.length) {
			container.find("svg").css("cssText", "");
			container.find("svg *").css("cssText", "");
			container.find(".ficon").css("cssText", "");
			container.find(".nav-icons-fill, .nav-icons-stroke, .notification-icon-stroke").css("cssText", "");
		}
	});
	
	// Clear workspace switcher nav trigger icon styles
	jQuery("#workspace-switcher-container .nav-trigger i").css("cssText", "");
}

// Update custom color picker label to show HEX value with edit icon
colorPickerUtils.updateCustomColorLabel = function(hexValue) {
	var $label = jQuery('.dew-custom-color-picker .dew-color-label');
	var $hexDisplay = jQuery('.dew-custom-color-picker .dew-color-hex');
	var $hexValue = jQuery('.dew-custom-color-picker .dew-hex-value');
	
	// Check if color is from predefined colors - if so, show default text
	var isPredefined = false;
	if (hexValue && hexValue.trim() !== '' && typeof window.isPredefinedDewColor === 'function') {
		isPredefined = window.isPredefinedDewColor(hexValue);
	}
	
	if (hexValue && hexValue.trim() !== '' && !isPredefined) {
		// Show HEX value and hide default text (only for custom colors)
		$label.hide();
		$hexValue.text(hexValue.toUpperCase());
		$hexDisplay.show();
	} else {
		// Show default text and hide HEX value (for predefined colors or empty)
		$label.show();
		$hexDisplay.hide();
	}
}

colorPickerUtils.applyChoosenColors=function(hex, oldColor){
	if(!colorPickerUtils.changeColorLoggedInPortal) {
		return;
	}
	
	// Generate palette for DEW mode color changes
	var isDew = false;
	var colorToApply = hex; // Default to original color
	
	// Use BrandColorUtils for DEW theme generation
	if (typeof window.BrandColorUtils !== 'undefined' && typeof window.TailwindPaletteGenerator !== 'undefined') {
		isDew = true;
		const hexWithHash = '#' + hex;
		
		// Apply the brand colors using the shared utility
		const result = window.BrandColorUtils.applyBrandColors(hexWithHash);
		
		// Check both body class and apply_dew_color preference
		// If apply_dew_color is true (checkbox checked), use palette 50
		// If apply_dew_color is false (checkbox unchecked), use direct hex
		var overrideAccessibleColor = jQuery("body").hasClass("override-accessible-color");

		var applyDewColorCheckbox = jQuery("#applyDewColor");
		var applyDewColor = applyDewColorCheckbox.length > 0 
			? applyDewColorCheckbox.is(":checked") 
			: (window.colorMode !== "override-accessible-color");
		
		// Use palette 50 if apply_dew_color is true (checkbox checked) OR if body doesn't have override-accessible-color
		// This ensures palette 50 is used when checkbox is checked, regardless of body class state
		if ((applyDewColor || !overrideAccessibleColor) && result && result.palette && result.palette['50']) {
			// Use the 50 version (lightest shade) for DEW mode
			colorToApply = result.palette['50'].replace('#', '');
		} else {
			colorToApply = hex;
		}
	}

	jQuery(".top_nav_bg").find(".new_nav_li").not("#tickets-menu-with-kanban-in-expanded-view").removeClass("open");
	colorPickerUtils.navbarTrigger(oldColor, isDew ? colorToApply : null);

}

colorPickerUtils.initColorPicker = function () {
	colpickPicker = this.getColorPicker();
	colpickPicker.addClass('hide');
	this.initialColor=jQuery("#dewTabColor").val();

	// Set default color if initialColor is empty
	if (!this.initialColor || this.initialColor.trim() === '') {
		this.initialColor = DEFAULT_COLOR;
		jQuery("#dewTabColor").val(DEFAULT_COLOR);
	}
	
	// Initialize currentlyAppliedColor with the saved color from DB
	if (window.portalPrefsCache && window.portalPrefsCache.modernTabColor) {
		colorPickerUtils.currentlyAppliedColor = window.portalPrefsCache.modernTabColor;
	} else if (this.initialColor) {
		colorPickerUtils.currentlyAppliedColor = this.initialColor;
	}

	colpickPicker.on('keydown', function (event) {
		if (event.keyCode === 13) {
			event.preventDefault();
		}
	});

	colpickPicker.colpick({
		flat: 'true',
		layout: 'hex',
		submit: 0,
		colorScheme: 'dark',
		color: this.initialColor.replace('#', ''),
		onChange: function ( hsb, hex, rgb) {
			const hexWithHash = '#' + hex;
			colorPickerUtils.applyChoosenColors(hex);
			jQuery('#dewTabColor').val(hexWithHash);
			// Update visual state - user is actively choosing a custom color from picker
			jQuery('.pickedColor').css('background', '').css('background-color', hexWithHash).css('background-image', 'none');
			jQuery('.dewPickedColor').css('background-color', hexWithHash).css('background-image', 'none');
			// Update label to show HEX value with edit icon
			colorPickerUtils.updateCustomColorLabel(hexWithHash);
		}
	});

	jQuery(".colpick_hue,.colpick_color_overlay2,.colpick_hex_field input,.colpick_hue_larr,.colpick_color,.colpick").addClass('colorpickerChooser');

	// setting rgb color from hexcode
	colorPickerUtils.parseRGB = function (tab_color) {
		var r = parseInt((tab_color.substring(1, 7)).substring(0, 2), 16);
		var g = parseInt((tab_color.substring(1, 7)).substring(2, 4), 16);
		var b = parseInt((tab_color.substring(1, 7)).substring(4, 6), 16);

		return {
			r: r,
			g: g,
			b: b
		};
	}

	// calculate and return nav bars and sub navbars 
	colorPickerUtils.calculateLightComponent = function (tab_color) {
		var rgb = colorPickerUtils.parseRGB(tab_color);
		var r = rgb.r;
		var g = rgb.g;
		var b = rgb.b;

		var lightness = 1 / 2 * (Math.max(r, g, b) + Math.min(r, g, b)) * (1 / 255) * 100;
		var tab_ctxt_color = lightness > 50 ? 'black' : 'white';
		var moreBtnHoverBackground = colorPickerUtils.toRgba(tab_ctxt_color, 0.2);
		var moreBtnHoverHighlight = colorPickerUtils.toRgba(tab_ctxt_color, 0.7);
		var moreHoverTextHighlight = tab_ctxt_color;

		return {
			tab_ctxt_color: tab_ctxt_color,
			moreBtnHoverBackground: moreBtnHoverBackground,
			moreBtnHoverHighlight: moreBtnHoverHighlight,
			moreHoverTextHighlight: moreHoverTextHighlight
		};
	}


	//apply the colors for expanded state
	colorPickerUtils.expandedNavbarRebranding = function (colPickValue, overrideDewColor) {
		var tab_color = '#' + colPickValue.toUpperCase();

		if (overrideDewColor) {
			var colorComponent = colorPickerUtils.calculateLightComponent(tab_color);
			var tab_ctxt_color = colorComponent.tab_ctxt_color;
			var moreBtnHoverBackground = colorComponent.moreBtnHoverBackground;
			var moreBtnHoverHighlight = colorComponent.moreBtnHoverHighlight;
			var moreHoverTextHighlight = colorComponent.moreHoverTextHighlight;
			// Same as legacy: darken tab color by 10% on the HSL lightness axis (was l = l - 10; toHsl).
			var tab_nav_bg = colorPickerUtils.adjustTabColorLightness(tab_color, -10);
			var rgba_tab_ctxt_color = colorPickerUtils.toRgba(tab_ctxt_color, 0.9)
		} else {
			var tab_ctxt_color = '';
			var moreBtnHoverBackground = '';
			var moreBtnHoverHighlight = '';
			var moreHoverTextHighlight = '';
			var tab_nav_bg = '';
			var rgba_tab_ctxt_color = '';
		}

		// When expanded, we already compute the "open" background (`tab_nav_bg`) used by the live preview.
		// Publish it as a CSS variable so React/SCSS consumers stay in sync.
		colorPickerUtils.applyLnbCssVariables({
			enabled: overrideDewColor,
			openBg: tab_nav_bg
		});

		if (colorPickerUtils.lnbPreviewUseCssVarsOnly && overrideDewColor) {
			return;
		}

		// LNB_LEGACY_INLINE_PREVIEW — remove this block once expanded LNB uses --frsh-lnb-* only.
		//selectors
		var topNav = jQuery(".top_nav_bg");
		var nav = topNav.find("nav");
		var newNavLi = nav.find(".new_nav_li").not("#tickets-menu-with-kanban-in-expanded-view");
		var adminActive = jQuery("li.active[data-tab-name='admin']");
		var omniChannelSpan = jQuery(".omnibar-placeholder");

		omniChannelSpan.css("cssText", "color: " + moreBtnHoverHighlight + " !important;");
		newNavLi.children(".dropdown-menu").css("cssText", "display: " + "none" + " !important;");

		newNavLi.on("click", function () {
			if (newNavLi.hasClass("open")) {
				newNavLi.css("cssText", "background-color: " + "" + " !important;");
			}
			if (jQuery(this).hasClass("open") === false) {
				jQuery(this).css("cssText", "background-color: " + tab_nav_bg + " !important;");
				jQuery(this).children(".dropdown-menu").css("cssText", "background-color: " + tab_nav_bg + " !important;");
				jQuery(this).children(".dropdown-menu").find("a").css("cssText", "background-color: " + tab_nav_bg + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
				jQuery(this).children(".dropdown-menu").find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
				jQuery(this).children(".dropdown-menu").find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");

			} else {
				jQuery(this).css("cssText", "background-color: " + "" + " !important;");
			}
		});

		var $tktsMenuInExpandedView = jQuery('#tickets-menu-with-kanban-in-expanded-view'),
		$tktsMenuItemsInExpandedView = $tktsMenuInExpandedView.children(".expanded-tickets-ul-menu");
		$tktsMenuInExpandedView.find('.tickets-menu-with-kanban-in-expanded-view-info').css("cssText", "background: " + 'transparent' + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
		$tktsMenuInExpandedView.css("cssText", "background-color: " + tab_nav_bg + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
		$tktsMenuItemsInExpandedView.css("cssText", "background-color: " + tab_nav_bg + " !important;");
		$tktsMenuItemsInExpandedView.find("a").css("cssText", "background-color: " + tab_nav_bg + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
		$tktsMenuInExpandedView.find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
		$tktsMenuInExpandedView.find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
		$tktsMenuInExpandedView.find("li a .sub").css("cssText", "color: " + moreBtnHoverHighlight + " !important");
		adminActive.find('a').css("cssText", "background-color: " + rgba_tab_ctxt_color + " !important;" + "color: " + tab_color + " !important;");

		jQuery(".top_nav_bg ul.header-tabs").children("li,#tickets-menu-with-kanban-in-expanded-view").find("ul").children("li").hover(function () {
			jQuery(this).children("a").css("cssText", "color: " + moreHoverTextHighlight + " !important;" + "background-color: " + moreBtnHoverBackground + " !important;");
			jQuery(this).children("a").find('.nav-icons-fill').css("cssText", "fill: " + moreHoverTextHighlight + " !important;");
			jQuery(this).children("a").find('.nav-icons-stroke').css("cssText", "stroke: " + moreHoverTextHighlight + " !important;");
		}, function () {
			jQuery(this).children("a").css("cssText", "background-color: " + tab_nav_bg + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
			jQuery(this).children("a").find('.nav-icons-fill').css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
			jQuery(this).children("a").find('.nav-icons-stroke').css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
		});

		adminActive.unbind('mouseenter mouseleave');
		// end LNB_LEGACY_INLINE_PREVIEW (expandedNavbarRebranding)
	}

	//convert the RGB and calculate return HSL 
	colorPickerUtils.RGBToHSL = function (r, g, b) {
		// Make r, g, and b fractions of 1
		r /= 255;
		g /= 255;
		b /= 255;

		// Find greatest and smallest channel values
		let cmin = Math.min(r, g, b),
			cmax = Math.max(r, g, b),
			delta = cmax - cmin,
			h = 0,
			s = 0,
			l = 0;
		// Calculate hue
		// No difference
		if (delta == 0)
			h = 0;
		// Red is max
		else if (cmax == r)
			h = ((g - b) / delta) % 6;
		// Green is max
		else if (cmax == g)
			h = (b - r) / delta + 2;
		// Blue is max
		else
			h = (r - g) / delta + 4;

		h = Math.round(h * 60);

		// Make negative hues positive behind 360°
		if (h < 0)
			h += 360;
		// Calculate lightness
		l = (cmax + cmin) / 2;

		// Calculate saturation
		s = delta == 0 ? 0 : delta / (1 - Math.abs(2 * l - 1));

		// Multiply l and s by 100
		s = +(s * 100).toFixed(1);
		l = +(l * 100).toFixed(1);

		return {
			h: h,
			s: s,
			l: l
		};
	}

	// Single path for “tweak tab color on the HSL lightness axis”: same mechanism the expanded
	// nav preview always used (`l - 10` → `toHsl`). deltaL negative = darker, positive = lighter.
	// Returns hsl(...) for CSS vars / inline styles (matches SCSS darken()/lighten() on L for preview).
	colorPickerUtils.adjustTabColorLightness = function (hex, deltaL) {
		if (!hex || deltaL === undefined || deltaL === null) return '';
		var normalized = hex.indexOf('#') === 0 ? hex : ('#' + hex);
		if (normalized.length < 7) return '';
		var rgb = colorPickerUtils.parseRGB(normalized);
		var hsl = colorPickerUtils.RGBToHSL(rgb.r, rgb.g, rgb.b);
		var nl = Math.max(0, Math.min(100, hsl.l + deltaL));
		return colorPickerUtils.toHsl(hsl.h, hsl.s, nl);
	};

	// Style breadcrumbs in header-top-bar
	colorPickerUtils.styleBreadcrumbs = function(moreBtnHoverHighlight, moreHoverTextHighlight) {
		var headerTopBar = jQuery("#header-top-bar");
		var headerPageTitleContainer = jQuery("#header-page-title-container");

		if (!headerTopBar.length && !headerPageTitleContainer.length) return;
		
		// Combine both containers for searching
		var containers = headerTopBar.add(headerPageTitleContainer);

		// Helper to clear dropdown styles
		var clearDropdownStyles = function() {
			containers.find(".breadcrumb-dropdown, .breadcrumb-dropdown *, .dropdown-toggle, .dropdown-toggle *").css("cssText", "");
		};

		// Clear dropdown styles at start
		clearDropdownStyles();

		// Helper to exclude dropdown elements
		var excludeDropdown = function($elements) {
			return $elements.filter(function() {
				var $el = jQuery(this);
				return !$el.closest(".breadcrumb-dropdown, .dropdown-toggle").length;
			});
		};

		// Helper to apply text color and add class for underline
		var applyTextColor = function(selector, includeUnderline) {
			var cssText = "color: " + moreBtnHoverHighlight + " !important;";
			if (includeUnderline) {
				cssText += " text-decoration: underline !important;";
			}
			excludeDropdown(containers.find(selector)).css("cssText", cssText);
		};

		// Helper to apply icon color
		var applyIconColor = function(selector) {
			var elements = containers.find(selector).not(function() {
				return jQuery(this).closest(".breadcrumb-dropdown, .dropdown-toggle").length > 0;
			});
			
			// Apply color to the element itself using inline style
			elements.css("cssText", "color: " + moreBtnHoverHighlight + " !important;");
			
			// Apply the same color to ::before pseudo-element using CSS custom property
			// Set CSS variable on each element so ::before can use it
			elements.each(function() {
				var $el = jQuery(this);
				// Set CSS custom property on the element (can be used by ::before)
				$el.css("--icon-before-color", moreBtnHoverHighlight);
			});
			
			// Create style rule for ::before pseudo-element that uses the CSS variable
			// Note: Pseudo-elements cannot be styled with inline styles, so we use a style tag
			var styleId = 'icon-before-style-' + selector.replace(/[^a-zA-Z0-9]/g, '-');
			var existingStyle = document.getElementById(styleId);
			if (existingStyle) {
				existingStyle.remove();
			}
			
			// Create style rule for ::before pseudo-element using CSS variable
			// Use body class context for higher specificity (matches SCSS structure)
			// Need maximum specificity to override existing SCSS rules
			var bodyClass = jQuery("body").hasClass("override-accessible-color") ? "body.modern-ui.override-accessible-color" : "body.modern-ui";
			
			// Build full selector with maximum specificity to override existing rules
			// Match the exact SCSS selector structure for better specificity
			var fullSelector = bodyClass + ' #header-top-bar ' + selector + '::before';
			var selectors = [fullSelector];
			
			// Also target header-page-title-container for ember breadcrumbs and icons
				var lastPart = selector.split(' ').pop(); // Get the last part (e.g., ".ficon-arrow-right")
				var pageTitleSelector = bodyClass + ' #header-page-title-container ' + lastPart + '::before';
				selectors.push(pageTitleSelector);
			
			// Combine all selectors with the same rule
			var cssRule = selectors.join(', ') + ' { color: var(--icon-before-color, ' + moreBtnHoverHighlight + ') !important; }';
			
			// Create and append style tag using native DOM methods
			// Append at the end of head to ensure it takes priority over existing stylesheets
			var styleTag = document.createElement('style');
			styleTag.id = styleId;
			styleTag.type = 'text/css';
			styleTag.textContent = cssRule;
			// Append at the end to ensure highest priority (last in cascade wins)
			document.head.appendChild(styleTag);
		};

		// Helper to apply SVG color
		var applySvgColor = function(selector) {
			var svgCss = "fill: " + moreBtnHoverHighlight + " !important; stroke: " + moreBtnHoverHighlight + " !important;";
			containers.find(selector).not(function() {
				return jQuery(this).closest(".breadcrumb-dropdown, .dropdown-toggle").length > 0;
			}).css("cssText", svgCss);
		};

		// Style breadcrumb text and links (with underline for links)
		var textSelectors = [
			{ sel: ".breadcrumb a", underline: true },
			{ sel: ".breadcrumb span", underline: false },
			{ sel: ".breadcrumbs_header a", underline: true },
			{ sel: ".breadcrumbs_header span", underline: false },
			{ sel: ".breadcrumb-item a", underline: true },
			{ sel: ".breadcrumb-item span", underline: false },
			{ sel: ".header-opt-menu a", underline: true },
			{ sel: ".header-opt-menu span", underline: false },
			{ sel: ".breadcrumb-title a", underline: true },
			{ sel: ".breadcrumb-title span", underline: false },
			{ sel: ".ember-breadcrumbs a", underline: true },
			{ sel: ".ember-breadcrumbs a.breadcrumb-item", underline: true },
			{ sel: ".ember-breadcrumbs span.breadcrumb-item", underline: false },
			{ sel: ".ember-breadcrumbs .ember-breadcrumb", underline: true },
			{ sel: ".ember-breadcrumbs button.breadcrumb-item", underline: true }
		];

		textSelectors.forEach(function(item) {
			applyTextColor(item.sel, item.underline);
		});

		// Style breadcrumb icons
		var iconSelectors = [
			".breadcrumb .ficon",
			".breadcrumb .ficon-arrow-right",
			".breadcrumb .chevron-right",
			".breadcrumbs_header .ficon",
			".breadcrumbs_header .delimiter",
			".breadcrumb-item .ficon",
			".ember-breadcrumbs .chevron-right",
			".ember-breadcrumbs .ficon"
		];

		iconSelectors.forEach(applyIconColor);

		// Style SVG elements
		var svgSelectors = [
			".breadcrumb svg",
			".breadcrumbs_header svg",
			".ember-breadcrumbs svg"
		];

		svgSelectors.forEach(applySvgColor);

		// Style header title text
		containers.find(".header_title, .header_title a, .header_title span").css("cssText", "color: " + moreBtnHoverHighlight + " !important;");

		// Add hover states for breadcrumb links (class handles underline)
		var linkSelector = ".breadcrumb a, .breadcrumbs_header a, .breadcrumb-item a, .header-opt-menu a, .breadcrumb-title a, .ember-breadcrumbs a, .ember-breadcrumbs .ember-breadcrumb, .ember-breadcrumbs .breadcrumb-item";
		excludeDropdown(containers.find(linkSelector)).hover(
			function() {
				jQuery(this).css("cssText", "color: " + moreHoverTextHighlight + " !important;");
			},
			function() {
				jQuery(this).css("cssText", "color: " + moreBtnHoverHighlight + " !important;");
			}
		);

		// Clear dropdown styles at end (safety measure)
		clearDropdownStyles();
	}

	// Style top nav icons (only stroke, not fill)
	colorPickerUtils.styleTopNavIcons = function(moreBtnHoverHighlight) {
		// Style workspace switcher nav trigger icon
		jQuery("#workspace-switcher-container .nav-trigger i").css("cssText", "color: " + moreBtnHoverHighlight + " !important;");
		
		// Generic function that applies styling to all SVG elements within a container
		var styleContainerIcons = function(selector) {
			var container = jQuery(selector);
			if (container.length) {
				// Target all SVG elements and all their descendants
				container.find("svg").each(function() {
					var $svg = jQuery(this);
					// Apply stroke to SVG root - remove fill, apply stroke
					$svg.css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");

					// Apply to all descendants - ensure ALL strokes are visible, including small internal ones
					$svg.find("*").each(function() {
						var $element = jQuery(this);
						var elementTag = $element[0].tagName ? $element[0].tagName.toLowerCase() : '';
						// Read stroke-width from attribute first (more reliable), then from CSS
						var elementStrokeWidth = $element.attr("stroke-width");
						if (!elementStrokeWidth || elementStrokeWidth === "none" || elementStrokeWidth === "0") {
							elementStrokeWidth = $element.css("stroke-width");
						}
						// Preserve other stroke-related attributes
						var strokeLinecap = $element.attr("stroke-linecap") || $element.css("stroke-linecap");
						var strokeMiterlimit = $element.attr("stroke-miterlimit") || $element.css("stroke-miterlimit");

						// Build CSS string with preserved attributes
						var cssString = "stroke: " + moreBtnHoverHighlight + " !important;";

						// Always apply stroke to all elements to ensure visibility
						// Preserve stroke-width if it exists and is valid, otherwise set a default
						if (elementStrokeWidth && elementStrokeWidth !== "none" && elementStrokeWidth !== "0" && !isNaN(parseFloat(elementStrokeWidth)) && parseFloat(elementStrokeWidth) > 0) {
							// Preserve existing stroke-width
							cssString += " stroke-width: " + elementStrokeWidth + " !important;";
						} else {
							// Set default stroke-width to ensure all strokes are visible
							// Use 1.5 as default to ensure even small strokes are visible
							cssString += " stroke-width: 1.5 !important;";
						}

						// Preserve stroke-linecap if it exists (important for line elements)
						if (strokeLinecap && strokeLinecap !== "none" && strokeLinecap !== "inherit") {
							cssString += " stroke-linecap: " + strokeLinecap + " !important;";
						}

						// Preserve stroke-miterlimit if it exists
						if (strokeMiterlimit && strokeMiterlimit !== "none" && strokeMiterlimit !== "inherit") {
							cssString += " stroke-miterlimit: " + strokeMiterlimit + " !important;";
						}

						$element.css("cssText", cssString);
					});
				});
				// Style font icons
				container.find(".ficon").css("cssText", "color: " + moreBtnHoverHighlight + " !important;");
				// Style elements with specific classes
				container.find(".nav-icons-fill").css("cssText", "fill: none !important;");
				container.find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
				// Style notification icon stroke class specifically
				container.find(".notification-icon-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
			}
		};

		// Apply styling to all specified containers
		["#my_work_icon", "#quick_help_container", "#user_notify_header", "#marketplace-apps-icon"].forEach(styleContainerIcons);
	}
}

// Helper function to get the actual checkbox state from hidden input or UI
colorPickerUtils.getActualCheckboxState = function() {
	var hiddenInput = jQuery("#applyDewColorHidden");
	if (hiddenInput.length > 0) {
		var hiddenValue = hiddenInput.val();
		return hiddenValue !== 'false' && hiddenValue !== false;
	}
	// Fallback: check itoggle UI or prop
	var checkbox = jQuery("#applyDewColor");
	if (checkbox.length > 0) {
		var buttonDom = checkbox.data('button-dom');
		return buttonDom ? jQuery(buttonDom).hasClass('active') : checkbox.prop('checked');
	}
	return true; // Default to enabled
};

colorPickerUtils.disable = function() {
	var applyDewColorCheckbox = jQuery("#applyDewColor");
	if (applyDewColorCheckbox.length > 0) {
		applyDewColorCheckbox.data('saved-checked-state', colorPickerUtils.getActualCheckboxState());
	}
	jQuery('.dew-apply-color-toggle').addClass('disabled');
	jQuery('.apply-dew-theme-toggle-content').addClass('disabled tooltip').attr('title', I18n.t('js_translations.themes.dew_color_disabled'));
};

colorPickerUtils.enable = function() {
	var applyDewColorCheckbox = jQuery("#applyDewColor");
	if (applyDewColorCheckbox.length > 0) {
		var savedState = applyDewColorCheckbox.data('saved-checked-state');
		var shouldBeChecked = savedState !== undefined ? savedState : colorPickerUtils.getActualCheckboxState();
		applyDewColorCheckbox.prop('checked', shouldBeChecked).trigger('change');
	}
	jQuery('.dew-apply-color-toggle').removeClass('disabled');
	jQuery('.apply-dew-theme-toggle-content').removeClass('disabled tooltip').removeAttr('title');
};

var ThemeUtil = {

	appliedTheme: '',

	previewTheme(themeId) {
		if(!colorPickerUtils.changeColorLoggedInPortal) {
			return;
		}
		var header = jQuery('.header');
		header.addClass('fs-theme-header');
		var oldTheme = header.attr('data-preview-theme') || this.appliedTheme || '';
		var newTheme = 'theme-'+themeId;
		header.removeClass(oldTheme).addClass(newTheme);
		header.attr('data-preview-theme', newTheme);
		
		// Remove override-accessible-color class from body
		jQuery("body").removeClass("override-accessible-color");

		colorPickerUtils.disable();
		// Remove inline styles from top nav bar, breadcrumbs, and icons to allow theme CSS to take effect
		colorPickerUtils.restoreTopNavStyles();
		colorPickerUtils.restoreBreadcrumbStyles();
		colorPickerUtils.sideNavbarRebranding('', false);
	},

	restoreTheme() {
		var header = jQuery('.header');

		if (header.attr('data-preview-theme')) {
			header.removeClass(header.attr('data-preview-theme'));
		}

		var hasUserAppliedTheme = jQuery('#toggle_holiday_theme').prop('checked');

		if(this.appliedTheme && hasUserAppliedTheme) {
			header.addClass('fs-theme-header').addClass(this.appliedTheme);
		} else {
			header.removeClass('fs-theme-header');
		}

		header.removeAttr('data-preview-theme');

		// Check if a theme is selected - if so, don't apply override-accessible-color (theme CSS should take precedence)
		var themeId = jQuery('#themeId').val();
		var hasTheme = themeId && themeId.trim() !== '';
		
		if (hasTheme) {
			// Theme is selected - don't add override-accessible-color class
			jQuery("body").removeClass("override-accessible-color");
			colorPickerUtils.disable();
		} else {
			// Check checkbox state if available, otherwise fall back to window.colorMode
			var applyDewColorCheckbox = jQuery("#applyDewColor");
			var applyDewColor = applyDewColorCheckbox.length > 0 
				? applyDewColorCheckbox.is(":checked") 
				: (window.colorMode !== "override-accessible-color");
			if (applyDewColor) {
				jQuery("body").removeClass("override-accessible-color");
			} else {
				jQuery("body").addClass("override-accessible-color");
			}
			if (jQuery('.dew-apply-color-toggle').hasClass('disabled')) {
				colorPickerUtils.enable();
			}
		}
	},

	resetTheme() {
		if(!colorPickerUtils.changeColorLoggedInPortal) {
			return;
		}
		var header = jQuery('.header');

		if (header.attr('data-preview-theme')) {    
			header.removeClass(header.attr('data-preview-theme'));
		}

		// Remove applied theme class if it exists
		if (this.appliedTheme) {
			header.removeClass(this.appliedTheme);
		}

		header.removeClass('fs-theme-header');
		header.removeAttr('data-preview-theme');
		if (jQuery('.dew-apply-color-toggle').hasClass('disabled')) {
			colorPickerUtils.enable();
		}
	}
}

jQuery(document).ready(function () {    
	// Store initial toggle state for tracking unsaved changes
	var initialApplyDewColorState = window.colorMode !== "override-accessible-color";

	// Store initial theme state for tracking unsaved changes
	colorPickerUtils.initialThemeId = jQuery('input#themeId').val() || '';
	
	// Portal form submission utilities - scoped to this file only
	var portalFormUtils = {
		initialThemeId: null,
		initialClassicUIEnabled: null,
		
		init: function() {
			// Store initial values when page loads
			this.initialThemeId = jQuery('input#themeId').val();
			// Use window.portalPrefsCache for the DB/initial value
			this.initialClassicUIEnabled = window.portalPrefsCache && window.portalPrefsCache.classicUIEnabled !== undefined 
				? window.portalPrefsCache.classicUIEnabled.toString() 
				: true;
		},
		
		// Check if user is switching from Classic UI to Freshworks DEW
		isSwitchingToDEW: function() {
			var currentClassicUIEnabled = jQuery('input[name="account[main_portal_attributes][preferences][classic_ui_enabled]"]:checked').val();
			
			return (this.initialClassicUIEnabled === 'true' && currentClassicUIEnabled === 'false');
		},
		
		// Check if theme has changed from initial value
		hasThemeChanged: function() {
			var currentThemeId = jQuery('input#themeId').val();
			
			return currentThemeId && currentThemeId !== this.initialThemeId;
		},
		
		// Show DEW switch confirmation modal
		showDEWSwitchModal: function() {
			var confirmMessage = I18n.t('js_translations.themes.dew_switch_confirmation');
			var title = I18n.t('js_translations.themes.dew_switch_title');
			
			ItilUtil.showFDPrompt(jQuery('<a href="javascript:void(0);" class="hide" id="dew-switch-alert" freshdialog-confirm="' + confirmMessage + '" data-title="' + title + '" data-targetid="dew-switch-modal"></a>'));
		},
		
		// Get theme display name by ID
		getThemeDisplayName: function(themeId) {
			// Use the exposed theme data from DEW_SUPPORTED_HOLIDAY_THEMES if available
			if (window.customizationData && window.customizationData.supportedHolidayThemes) {
				var theme = window.customizationData.supportedHolidayThemes.find(function(t) { 
					return t.id.toString() === themeId.toString(); 
				});
				if (theme && theme.display_name) {
					return I18n.t('js_translations.themes.' + theme.display_name);
				}
			}
			return 'Theme';
		},
		
		// Show modal with confirmation message
		showSaveModal: function() {
			var currentThemeId = jQuery('input#themeId').val();
			var themeName = this.getThemeDisplayName(currentThemeId);
			
			var confirmMessage = I18n.t('js_translations.themes.theme_change_confirmation');
			var title = I18n.t('js_translations.themes.theme_change_title', { theme_name: themeName });

			ItilUtil.showFDPrompt(jQuery('<a href="javascript:void(0);" class="hide" id="theme-change-alert" freshdialog-confirm="' + confirmMessage + '" data-title="' + title + '" data-submit-label="' + I18n.t('enable') + '" data-targetid="save-confirm-modal"></a>'));
		},
		
		// Submit the form directly without modal
		submitForm: function() {
			// Clear change markers when form is submitted (changes are being saved)
			var applyDewColorCheckbox = jQuery("#applyDewColor");
			if (applyDewColorCheckbox.length > 0) {
				applyDewColorCheckbox.removeAttr('data-toggle-changed');
			}
			jQuery('#save-link-button').button('loading');
			jQuery('#account_submit').click();
		},
		
		// Handle save button click with dynamic modal behavior
		handleSaveClick: function() {
			if (this.isSwitchingToDEW()) {
				this.showDEWSwitchModal();
			} else if (this.hasThemeChanged()) {
				this.showSaveModal();
			} else {
				this.submitForm();
			}
		}
	};

	// Initialize portal form utilities
	portalFormUtils.init();

	// TODO [CLEANUP_CLASSIC_UI]: Remove pre-rendering logic when Classic UI is deprecated
	// Prerender rule registration using GenericSpeculationRulesUtils
	window.GenericSpeculationRulesUtils.createRules({
		featureName: 'classic_preview',
		rules: {
			prerender: [{
				urls: function() {
					// If already on Classic mode (classicUIEnabled='true'), redirect without params
					if (window.portalPrefsCache && window.portalPrefsCache.classicUIEnabled === 'true') {
						return ['/account/portal-preference'];
					}
					// If on DEW mode (classicUIEnabled='false'), use preview param to preview Classic
					return [window.GenericSpeculationRulesUtils.buildUrl('/account/portal-preference', { preview: 'classic' })];
				},
				eagerness: 'immediate'
			}]
		},
		condition: function() {
			return jQuery('#freshworks_dew').is(':checked');
		}
	});
	
	// Handle save button click
	jQuery(document).on('click', '#save-link-button', function(e) {
		e.preventDefault();
		portalFormUtils.handleSaveClick();
	});
	
	// Handle modal confirmation
	jQuery(document).on('click', '#save-confirm-modal [data-submit]', function(){
		portalFormUtils.submitForm();
	});
	
	// Handle DEW switch modal confirmation
	jQuery(document).on('click', '#dew-switch-modal [data-submit]', function(){
		portalFormUtils.submitForm();
	});
	
	jQuery("#side-nav-trigger").on("click", function () {
		colorPickerUtils.navbarTrigger();
	});

	jQuery('.fileAdminUpload').on("change", function(){
		logoUtils.formSubmitOnLogoChange();
	});

	colorPickerUtils.overrideAccessibleColorBasedOnToggle = function() {
		var applyDewColorCheckbox = jQuery("#applyDewColor");
		
		// Only apply changes if checkbox exists (portal preference page)
		// On other pages, respect the server-side rendered class state
		if (!applyDewColorCheckbox.length) {
			return;
		}

		var applyDewColor = applyDewColorCheckbox.is(":checked");
		
		if (colorPickerUtils.changeColorLoggedInPortal) {
			if (applyDewColor) {
				jQuery("body").removeClass("override-accessible-color");
				colorPickerUtils.restoreTopNavStyles();
				colorPickerUtils.restoreBreadcrumbStyles();
				colorPickerUtils.sideNavbarRebranding('', false);
			} else {
				jQuery("body").addClass("override-accessible-color");
			}
		}
	};

	// Handle applyDewColor toggle change event
	// Updates hidden input value and applies override-accessible-color class based on toggle state
	jQuery("#applyDewColor").on("change", function(ev) {
		var isChecked = jQuery(this).is(":checked");
		
		// Track toggle change - mark as changed if different from initial state
		if (initialApplyDewColorState !== null && isChecked !== initialApplyDewColorState) {
			// Toggle state has changed - mark as changed using data attribute on the element itself
			jQuery(this).attr('data-toggle-changed', 'true');
		} else {
			// Toggle state matches initial - remove change marker
			jQuery(this).removeAttr('data-toggle-changed');
		}
		
		// Update hidden input value for form submission
		if (jQuery(this).hasClass('pseudoCheckbox')) {
			jQuery(this).siblings('[rel=pseudo]').val(isChecked ? true : false);
		}

		if (colorPickerUtils.changeColorLoggedInPortal) {
			// Apply override-accessible-color class based on toggle state only for current portal
			if (isChecked) {
				jQuery("body").removeClass("override-accessible-color");
				colorPickerUtils.restoreTopNavStyles();
				colorPickerUtils.restoreBreadcrumbStyles();
				colorPickerUtils.sideNavbarRebranding('', false);
			} else {
				jQuery("body").addClass("override-accessible-color");
			}
			
			var currentColor = jQuery('#dewTabColor').val();
			// Reapply the chosen color if any
			if (currentColor && currentColor.trim() !== '') {
				colorPickerUtils.applyChoosenColors(currentColor.replace('#', ''), currentColor);
			}
		}
	});

	jQuery(this).on("click", function () {
		colorPickerUtils.navbarTrigger();
	});

	jQuery("#moreBtn").mouseenter(function () {
		colorPickerUtils.navbarTrigger();
	});

	colorPickerUtils.initColorPicker();
	
	jQuery(document).on('click', function (e) {
		e.stopPropagation();
		
		const $target = jQuery(e.target);
		
		// Check if clicking inside color picker elements
		const isColorPickerElement = $target.hasClass("colorpickerChooser");
		// Check if clicking on the picker trigger (anywhere within .dew-custom-color-picker)
		const $pickerTrigger = $target.closest(".picker_trigger");
		const isPickerTrigger = $target.hasClass("picker_trigger") || $pickerTrigger.length > 0;
		
		// Hide picker if clicking outside color picker elements
		if (!isColorPickerElement) {
			colpickPicker.hide();
			jQuery(".dew-custom-color-picker").removeClass('pickerOpen');
		}

		if (isPickerTrigger) {
			// Show the picker first
			colpickPicker.show().addClass('colorChanged');
			jQuery(".dew-custom-color-picker").addClass('pickerOpen');
		}

	})

	colorPickerUtils.checkConfirmation=function(){
		var confirmFlag = confirm(colorPickerUtils.confirmMsg);
		return confirmFlag;
	}

	colorPickerUtils.performUnsavedNavigation = function () {
		var hasColorChanged = jQuery('.colorChanged').length > 0;
		var applyDewColorCheckbox = jQuery("#applyDewColor");
		var hasToggleChanged = applyDewColorCheckbox.length > 0 && applyDewColorCheckbox.attr('data-toggle-changed') === 'true';
		
		var currentThemeId = jQuery('input#themeId').val() || '';
		var hasThemeChanged = currentThemeId !== (colorPickerUtils.initialThemeId || '');
		if (hasColorChanged || hasToggleChanged || hasThemeChanged) {
			var confirmChoice = colorPickerUtils.checkConfirmation();
			if (confirmChoice) {
				colorPickerUtils.sideNavRedirection = true;
				
				// Restore initial toggle state if changed
				if (hasToggleChanged && initialApplyDewColorState !== null) {
					var applyDewColorCheckbox = jQuery("#applyDewColor");
					if (applyDewColorCheckbox.length > 0) {
						applyDewColorCheckbox.prop('checked', initialApplyDewColorState);
						if (applyDewColorCheckbox.hasClass('pseudoCheckbox')) {
							applyDewColorCheckbox.siblings('[rel=pseudo]').val(initialApplyDewColorState ? 'true' : 'false');
						}
						applyDewColorCheckbox.removeAttr('data-toggle-changed');
					}
					
					// Restore body class based on initial toggle state
					if (initialApplyDewColorState) {
						jQuery("body").removeClass("override-accessible-color");
						colorPickerUtils.restoreTopNavStyles();
						colorPickerUtils.restoreBreadcrumbStyles();
						colorPickerUtils.sideNavbarRebranding('', false);
					} else {
						jQuery("body").addClass("override-accessible-color");
					}
				}

				// Restore theme if it was changed
				if (hasThemeChanged) {
					var themeToRestore = colorPickerUtils.initialThemeId || '';
					jQuery('input#themeId').val(themeToRestore);

					if (themeToRestore.trim()) {
						ThemeUtil.restoreTheme();
					} else {
						ThemeUtil.resetTheme();
					}
				}
				
				// Restore initial color (handles both color change and toggle change scenarios)
				if (colorPickerUtils.initialColor) {
					colorPickerUtils.applyChoosenColors(colorPickerUtils.initialColor.replace('#', ''), colorPickerUtils.initialColor);
				}
			} else {
				NProgress.done();
			}
			return confirmChoice;
		}
	}
	var appliedThemeId = jQuery('input#themeId').val();
	if(appliedThemeId) {
		jQuery('input#' + appliedThemeId).prop('checked', true);
		ThemeUtil.appliedTheme = 'theme-'+appliedThemeId;
	}

	colorPickerUtils.navigatePortalPreferenceFromMenuTabLink = function (href) {
		var hasColorChanged = jQuery('.colorChanged').length > 0;
		var applyDewColorCheckbox = jQuery("#applyDewColor");
		var hasToggleChanged = applyDewColorCheckbox.length > 0 && applyDewColorCheckbox.attr('data-toggle-changed') === 'true';
		var currentThemeId = jQuery('input#themeId').val() || '';
		var hasThemeChanged = currentThemeId !== (colorPickerUtils.initialThemeId || '');
		if (hasColorChanged || hasToggleChanged || hasThemeChanged) {
			var target = href;
			if(target && colorPickerUtils.performUnsavedNavigation()) {
				if(target) {
					return window.location.href = target;
				}
			}
			else{
				return false;
			}
		}

		jQuery('input#themeId').val(appliedThemeId);
		ThemeUtil.restoreTheme();
	};

	colorPickerUtils.onPortalPreferenceMenuTabClick = function () {
		return colorPickerUtils.navigatePortalPreferenceFromMenuTabLink(jQuery(this).attr("href"));
	};

	// confirmation pop-up for redirection without saving
	jQuery('#fs-side-nav .menu-tab').on("click", colorPickerUtils.onPortalPreferenceMenuTabClick);


});
