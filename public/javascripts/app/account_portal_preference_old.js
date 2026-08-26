// TODO [CLEANUP_CLASSIC_UI]: Remove the file when Classic UI is sunset

var colorPickerUtils = {
   confirmMsg: I18n.t("js_translations.railnav.nav_color_msg"),
    sideNavRedirection: false, // restricts multi-highlight of side nav bar when redirecting without save
    changeColorLoggedInPortal: true
};
var logoUtils = {};

// Default color constants
var DEFAULT_COLOR = '#12344D';

logoUtils.formSubmitOnLogoChange = function(){
    var form = jQuery("#edit_form");
    if ( form.valid() ) {
        jQuery("#favicon_option").val("update_favicon");
        form.submit();
    }
};


colorPickerUtils.getColorPicker = function () {
    return jQuery("#picker");
}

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

colorPickerUtils.checkIfDefaultColor = function (tab_color) {
    return tab_color === DEFAULT_COLOR;
}



colorPickerUtils.wcagWarning = function (tab_color) {
    if (this.checkIfDefaultColor(tab_color)) {
        jQuery("#wcagWarning").addClass('hide');
        jQuery("#wcagWarningClassic").addClass('hide');
    } else {
        jQuery("#wcagWarning").removeClass('hide');
        jQuery("#wcagWarningClassic").removeClass('hide');
    }
}

colorPickerUtils.setNavbarColor = function (tab_color) {
    jQuery('#tabColor').val(tab_color);
    jQuery('#showColorText').text(tab_color);
}

//apply the choosen color to nav bar 
colorPickerUtils.navbarTrigger = function (oldColor) {
    var colPickValue = oldColor ? oldColor :jQuery("#picker").val();
    if (colPickValue) {
        this.sideNavbarRebranding('#' + colPickValue);
        if (jQuery(".top_nav_bg.expanded").length > 0) {
            colorPickerUtils.expandedNavbarRebranding(colPickValue);
        }
    }
}

colorPickerUtils.sideNavbarRebranding = function (selectedColor) {
    colorPickerUtils.setNavbarColor(selectedColor);
    var tab_color = selectedColor.toUpperCase();
    this.wcagWarning(tab_color);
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
    
    var topNav = jQuery(".top_nav_bg");
    var nav = topNav.find("nav");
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

    newNavLi.on("click", function () {
        jQuery(this).css("cssText", "background-color: " + "" + " !important;");
        jQuery(this).children(".dropdown-menu").css("cssText", "background-color: " + tab_color + " !important;" + "color: " + tab_ctxt_color + " !important;");
        jQuery(this).children(".dropdown-menu").find("a").css("cssText", "background-color: " + tab_color + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
        jQuery(this).children(".dropdown-menu").find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
        jQuery(this).children(".dropdown-menu").find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
    });

    
    ulChildli.children("a").find('.more-menu-title').css("cssText", "color: " + moreBtnHoverHighlight + " !important");
    
    ulChildli.children("a").find('.ficon-arrow-right').css("cssText", "color: " + moreBtnHoverHighlight + " !important");

    listItem.children("a").css("cssText", "background-color: " + "transparent" + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
    listItem.children("a").find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
    listItem.children("a").find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");

    listItem.find(".ficon-more").css("cssText", "color: " + moreBtnHoverHighlight + " !important");

    if(!colorPickerUtils.sideNavRedirection){
        moreBtn.find("a").css("cssText", "background-color: " + colorPickerUtils.toRgba(tab_ctxt_color, 0.9) + " !important;" + "color: " + tab_color + " !important;");
        moreBtn.find(".nav-icons-fill").css("cssText", "fill: " + tab_color + " !important;");
        moreBtn.find(".nav-icons-stroke").css("cssText", "stroke: " + tab_color + " !important;");
    }
    moreBtn.hover(function () {
        jQuery(this).children("a").css("cssText", "background-color: " + moreBtnHoverBackground + " !important;" + "color: " + moreHoverTextHighlight + " !important;");
    }, function () {
        if(!colorPickerUtils.sideNavRedirection) {
            jQuery(this).children("a").css("cssText", "background-color: " + colorPickerUtils.toRgba(tab_ctxt_color, 0.9) + " !important;" + "color: " + tab_color + " !important;");
        }
    });

    listItem.hover(function () {
        if (jQuery(this)[0] !== moreBtn[0]) {
            jQuery(this).children("a").css("cssText", "background-color: " + moreBtnHoverBackground + " !important;" + "color: " + moreHoverTextHighlight + " !important;" );
            jQuery(this).children("a").find(".nav-icons-fill").css("cssText", "fill: " + moreHoverTextHighlight + " !important;" );
            jQuery(this).children("a").find(".nav-icons-stroke").css("cssText", "stroke: " + moreHoverTextHighlight + " !important;" );
            jQuery(this).children("a").find("span.ficon-more").css("cssText", "color: " + moreBtnHoverHighlight + " !important;" );
            if (moreBtn.hasClass("hide") && !colorPickerUtils.sideNavRedirection) {
                listItemActiveChildAnchor.css("cssText", "background-color: " + colorPickerUtils.toRgba(tab_ctxt_color, 0.9) + " !important;" + "color: " + tab_color + " !important;" );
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
                listItemActiveChildAnchor.css("cssText", "background-color: " + colorPickerUtils.toRgba(tab_ctxt_color, 0.9) + " !important;" + "color: " + tab_color  + " !important;" );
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
        listItemActiveChildAnchor.css("cssText", "background-color: " + colorPickerUtils.toRgba(tab_ctxt_color, 0.9) + " !important;" + "color: " + tab_color + " !important;");
        listItemActiveChildAnchor.find(".nav-icons-fill").css("cssText", "fill: " + tab_color + " !important;");
        listItemActiveChildAnchor.find(".nav-icons-stroke").css("cssText", "stroke: " + tab_color + " !important;");
        listItemActiveChildAnchor.children("span.ficon-more").css("cssText", "color: " + moreBtnHoverHighlight + " !important");
    }
}
colorPickerUtils.applyChoosenColors=function( hex,oldColor){
    jQuery(".top_nav_bg").find(".new_nav_li").not("#tickets-menu-with-kanban-in-expanded-view").removeClass("open");
    colorPickerUtils.navbarTrigger(oldColor);
    colpickPicker.val(hex).css('border-color', '#' + hex);
}

colorPickerUtils.initColorPicker = function () {
    colpickPicker = this.getColorPicker();
    colpickPicker.addClass('hide');
    this.initialColor=jQuery("#showColorText").text()
    
    // Set default color if initialColor is empty
    if (!this.initialColor || this.initialColor.trim() === '') {
        this.initialColor = DEFAULT_COLOR;
        jQuery("#showColorText").text(DEFAULT_COLOR);
        jQuery("#tabColor").val(DEFAULT_COLOR);
    }
    
    jQuery(".pickedColor").css('background-color',this.initialColor);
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
        onChange: function ( hsb, hex, rgb) {
            colorPickerUtils.applyChoosenColors(hex);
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
        var moreBtnHoverBackground = this.checkIfDefaultColor(tab_color) ? '#345C7C' : colorPickerUtils.toRgba(tab_ctxt_color, 0.2);
        var moreBtnHoverHighlight = this.checkIfDefaultColor(tab_color) ? '#BBDCFE' : colorPickerUtils.toRgba(tab_ctxt_color, 0.7);
        var moreHoverTextHighlight = this.checkIfDefaultColor(tab_color) ? '#ffffff' : tab_ctxt_color;

        return {
            tab_ctxt_color: tab_ctxt_color,
            moreBtnHoverBackground: moreBtnHoverBackground,
            moreBtnHoverHighlight: moreBtnHoverHighlight,
            moreHoverTextHighlight: moreHoverTextHighlight
        };
    }




    //apply the colors for expanded state
    colorPickerUtils.expandedNavbarRebranding = function (colPickValue) {
        var tab_color = '#' + colPickValue.toUpperCase();
        var rgb = colorPickerUtils.parseRGB(tab_color);
        var r = rgb.r;
        var g = rgb.g;
        var b = rgb.b;
        var hsl = colorPickerUtils.RGBToHSL(r, g, b);
        var h = hsl.h;
        var s = hsl.s;
        var l = hsl.l;
        l = l - 10; //darkening the color by 10%

        var colorComponent = colorPickerUtils.calculateLightComponent(tab_color);
        var tab_ctxt_color = colorComponent.tab_ctxt_color;
        var moreBtnHoverBackground = colorComponent.moreBtnHoverBackground;
        var moreBtnHoverHighlight = colorComponent.moreBtnHoverHighlight;
        var moreHoverTextHighlight = colorComponent.moreHoverTextHighlight;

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
                jQuery(this).css("cssText", "background-color: " + colorPickerUtils.toHsl(h, s, l) + " !important;");
                jQuery(this).children(".dropdown-menu").css("cssText", "background-color: " + colorPickerUtils.toHsl(h, s, l) + " !important;");
                jQuery(this).children(".dropdown-menu").find("a").css("cssText", "background-color: " + colorPickerUtils.toHsl(h, s, l) + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
                jQuery(this).children(".dropdown-menu").find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
                jQuery(this).children(".dropdown-menu").find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");

            } else {
                jQuery(this).css("cssText", "background-color: " + "" + " !important;");
            }
        });

        var $tktsMenuInExpandedView = jQuery('#tickets-menu-with-kanban-in-expanded-view'),
        $tktsMenuItemsInExpandedView = $tktsMenuInExpandedView.children(".expanded-tickets-ul-menu");
        $tktsMenuInExpandedView.find('.tickets-menu-with-kanban-in-expanded-view-info').css("cssText", "color: " + moreBtnHoverHighlight + " !important;");
        $tktsMenuInExpandedView.css("cssText", "background-color: " + colorPickerUtils.toHsl(h, s, l) + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
        $tktsMenuItemsInExpandedView.css("cssText", "background-color: " + colorPickerUtils.toHsl(h, s, l) + " !important;");
        $tktsMenuItemsInExpandedView.find("a").css("cssText", "background-color: " + colorPickerUtils.toHsl(h, s, l) + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
        $tktsMenuInExpandedView.find(".nav-icons-fill").css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
        $tktsMenuInExpandedView.find(".nav-icons-stroke").css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
        $tktsMenuInExpandedView.find("li a .sub").css("cssText", "color: " + moreBtnHoverHighlight + " !important");
        adminActive.find('a').css("cssText", "background-color: " + colorPickerUtils.toRgba(tab_ctxt_color, 0.9) + " !important;" + "color: " + tab_color + " !important;");

        jQuery(".top_nav_bg ul.header-tabs").children("li,#tickets-menu-with-kanban-in-expanded-view").find("ul").children("li").hover(function () {
            jQuery(this).children("a").css("cssText", "color: " + moreHoverTextHighlight + " !important;" + "background-color: " + moreBtnHoverBackground + " !important;");
            jQuery(this).children("a").find('.nav-icons-fill').css("cssText", "fill: " + moreHoverTextHighlight + " !important;");
            jQuery(this).children("a").find('.nav-icons-stroke').css("cssText", "stroke: " + moreHoverTextHighlight + " !important;");
        }, function () {
            jQuery(this).children("a").css("cssText", "background-color: " + colorPickerUtils.toHsl(h, s, l) + " !important;" + "color: " + moreBtnHoverHighlight + " !important;");
            jQuery(this).children("a").find('.nav-icons-fill').css("cssText", "fill: " + moreBtnHoverHighlight + " !important;");
            jQuery(this).children("a").find('.nav-icons-stroke').css("cssText", "stroke: " + moreBtnHoverHighlight + " !important;");
        });

        adminActive.unbind('mouseenter mouseleave');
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


}

colorPickerUtils.disable = function() {
    jQuery('.color-picker-wrapper').addClass('disabled tooltip');
    jQuery('.color-picker-wrapper').attr('title', I18n.t('js_translations.themes.menu_color_disabled'));
    jQuery('.picker_trigger:not(.classic)').addClass('disabled');
}

colorPickerUtils.enable = function() {
    jQuery('.color-picker-wrapper').removeClass('disabled tooltip');
    jQuery('.picker_trigger:not(.classic)').removeClass('disabled');
}


var ThemeUtil = {

    appliedTheme: '',

    previewTheme(themeId) {
        var header = jQuery('.header');
        header.addClass('fs-theme-header');
        var oldTheme = header.attr('data-preview-theme') || this.appliedTheme || '';
        var newTheme = 'theme-'+themeId;
        header.removeClass(oldTheme).addClass(newTheme);
        header.attr('data-preview-theme', newTheme);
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
    },

    resetTheme() {
        var header = jQuery('.header');

        if (header.attr('data-preview-theme')) {    
            header.removeClass(header.attr('data-preview-theme'));
        }

        header.removeClass('fs-theme-header');
    }
}

jQuery(document).ready(function () {
    // Portal form submission utilities for Classic UI (no modals, direct submit) - scoped to this file only
    var portalFormUtils = {
        initialClassicUIEnabled: null,
        
        // Initialize the form utilities
        init: function() {
            // Use window.portalPrefsCache for the DB/initial value
            this.initialClassicUIEnabled = window.portalPrefsCache && window.portalPrefsCache.classicUIEnabled !== undefined 
                ? window.portalPrefsCache.classicUIEnabled.toString() 
                : 'true';
        },

        // Show Classic UI switch confirmation modal
        showClassicSwitchModal: function() {
            var confirmMessage = I18n.t('js_translations.themes.classic_retirement_confirmation', { retirement_date: window.classic_retirement_date });
            var title = I18n.t('js_translations.themes.classic_retirement_title');
            
            ItilUtil.showFDPrompt(jQuery('<a href="javascript:void(0);" class="hide" id="classic-switch-alert" freshdialog-confirm="' + confirmMessage + '" data-title="' + title + '" data-submit_label="' + I18n.t('js_translations.themes.enable_anyway') + '" data-targetid="classic-switch-modal"></a>'));
        },
        
        // Submit the form directly without any modals
        submitForm: function() {
            // Set the visible save button to loading state
            jQuery('#save-link-button').button('loading');
            
            jQuery('#account_submit').click();
        },
        
        handleSaveClick: function() {
            if (this.isSwitchingToClassic()) {
                this.showClassicSwitchModal();
            } else {
                this.submitForm();
            }
        },
        
        // Check if user is switching from DEW to Classic UI
        isSwitchingToClassic: function() {
            var currentClassicUIEnabled = jQuery('input[name="account[main_portal_attributes][preferences][classic_ui_enabled]"]:checked').val();
            return (this.initialClassicUIEnabled === 'false' && currentClassicUIEnabled === 'true');
        }
    };

    // Prerender rule registration using GenericSpeculationRulesUtils
    window.GenericSpeculationRulesUtils.createRules({
        featureName: 'dew_preview',
        rules: {
            prerender: [{
                urls: function() {
                    // If already on DEW mode (classicUIEnabled='false'), redirect without params
                    if (window.portalPrefsCache && window.portalPrefsCache.classicUIEnabled === 'false') {
                        return ['/account/portal-preference'];
                    }
                    // If on Classic mode (classicUIEnabled='true'), use preview param to preview DEW
                    return [window.GenericSpeculationRulesUtils.buildUrl('/account/portal-preference', { preview: 'dew' })];
                },
                eagerness: 'immediate'
            }]
        },
        condition: function() {
            return jQuery('#classic_ui').is(':checked');
        }
    });

    // Initialize portal form utilities
    portalFormUtils.init();
    // Handle save button click - direct submit in Classic UI mode
    jQuery(document).on('click', '#save-link-button', function(e) {
        e.preventDefault();
        portalFormUtils.handleSaveClick();
    });

    // Handle Classic switch modal confirmation
    jQuery(document).on('click', '#classic-switch-modal [data-submit]', function(){
        portalFormUtils.submitForm();
    });
    
    jQuery("#side-nav-trigger").on("click", function () {
        colorPickerUtils.navbarTrigger();
    });

    jQuery('.fileAdminUpload').on("change", function(){
        logoUtils.formSubmitOnLogoChange();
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
        if (!jQuery(e.target).hasClass("colorpickerChooser")) {
            colpickPicker.hide();
            // Show the color picker info when picker is hidden
            jQuery('.color-picker-info').show();
        }

            if (jQuery(e.target).hasClass("picker_trigger")) {
                colpickPicker.show().addClass('colorChanged');
                // Hide the color picker info when picker is shown
                jQuery('.color-picker-info').hide();
            } 

    })

    colorPickerUtils.checkConfirmation=function(){
        var confirmFlag = confirm(colorPickerUtils.confirmMsg);
        return confirmFlag;
    }

    colorPickerUtils.performUnsavedNavigation = function () {
        if (jQuery('.colorChanged').length > 0) {
            var confirmChoice = colorPickerUtils.checkConfirmation();
            if (confirmChoice) {
                colorPickerUtils.sideNavRedirection = true;
                colorPickerUtils.applyChoosenColors(colorPickerUtils.initialColor.replace('#', ''), colorPickerUtils.initialColor);
            } else {
                NProgress.done();
            }
            return confirmChoice;
        }
    }
    var appliedThemeId = jQuery('input#themeId').val() || jQuery('input#themeIdClassic').val();
    if(appliedThemeId) {
        jQuery('input#' + appliedThemeId).prop('checked', true);
        ThemeUtil.appliedTheme = 'theme-'+appliedThemeId;
        var hasUserAppliedTheme = jQuery('#toggle_holiday_theme').prop('checked');  // theme toggle inside profile popup
        colorPickerUtils.disable();
        if(hasUserAppliedTheme) {
            jQuery('[data-theme-id='+appliedThemeId+']:not(.classic-theme-card)').addClass('disabled'); // to disable preview of applied theme.
        }
    }

    // confirmation pop-up for redirection without saving
    jQuery('#fs-side-nav .menu-tab').on("click", function () {
        if (jQuery('.colorChanged').length > 0) {
            var target = jQuery(this).attr("href");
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
        jQuery('input#themeIdClassic').val(appliedThemeId);
        ThemeUtil.restoreTheme();
    });

    jQuery('.themes-list .preview').on('click.fs-theme', function() {
        var previewDiv = jQuery(this);
        var previewThemeId = previewDiv.attr('data-theme-id');
        if (previewDiv.hasClass('previewed')) {
            // clicked on hide preview
            ThemeUtil.restoreTheme();
            previewDiv.find('span').text(I18n.t('js_translations.themes.preview'));
        } else {
            // clicked on other/own theme preview
            jQuery('.themes-list .preview.previewed span').text(I18n.t('js_translations.themes.preview'));
            jQuery('.themes-list .preview.previewed').removeClass('previewed');
            ThemeUtil.previewTheme(previewThemeId);
            previewDiv.find('span').text(I18n.t('js_translations.themes.hide_preview'));
        }
        previewDiv.toggleClass('previewed');
        // hide banner if preview is clicked
        jQuery('.fs-theme-banner').hide();
    })

    jQuery('.themes-list input[type="checkbox"]').on('click.fs-theme', function () {
        var checkbox = jQuery(this);
        if (checkbox.prop('checked')) {
            // only one theme can be checked.
            jQuery('.themes-list input[type="checkbox"]').prop('checked', false);
            jQuery(this).prop('checked', true);
            jQuery('input#themeId').val(checkbox.attr('id'));
            jQuery('input#themeIdClassic').val(checkbox.attr('id'));
            colorPickerUtils.disable();
        }
        else {
            jQuery('input#themeId').val('');
            jQuery('input#themeIdClassic').val('');
            colorPickerUtils.enable();
        }
    });

});