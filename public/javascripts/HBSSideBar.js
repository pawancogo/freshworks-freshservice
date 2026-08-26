/**
*   @file: HBSSideBar.js
*   @description: Used for rendering items in sidebar
*   @author: Prabakaran Raja <prabakaran.raja@freshworks.com>
**/

/*

    options:
        template (function)     : Compiled HBS Template to be rendered inside the sidebar
        data (Object)           : The data to be provided to the template
        theme_class (String)    : Themes for close button - Values - "light", "dark". Default: "light"
        sidebar_class           : Optional Classes to add to #hbs_sidebar

    event listener functions:
        beforeClose (function)  : Function to be called before closing the sidebar
        afterClose (function)   : Function to be called after closing the sidebar
        afterRender (function)  : Function to be called after rendering the sidebar

    util functions:
        hide (function)         : Function to be called for hiding the sidebar without affecting any content / data in it
        show (function)         : Function to be called for showing the sidebar after hide()
        toggle (function)       : Function to be called for toggling between the view of the sidebar
        close (function)        : Function to be called for force closing the sidebar

    =====================================================
    Sample usage:
    -------------

    new HBSSideBar({
        template: HBSUtils.getTemplate('error'),
        data: {},
        beforeClose: function() {
            var confirm_val = confirm("Do you want to close?");
            return confirm_val;
        }
    });


*/

var HBSSideBar = function(options) {
    
    if(CURRENT_SIDEBAR != null)
        CURRENT_SIDEBAR.sidebarClose();
    
    this.options = options;
    var _self = this;
    this.objActive = true;
    CURRENT_SIDEBAR = this;

	this.render = function() {
        if(this.objActive) {
            this.hide();
            jQuery('#hbs_sidebar-content').html(_self.options.template(_self.options.data));
            this.show();
            if(typeof this.options.afterRender === 'function')
                this.options.afterRender(_self);
            return jQuery("#hbs_sidebar");
        }
	}

    this.initiateClose = function() {
        if(this.objActive) {
            if(this.options.beforeClose) {
                if(this.options.beforeClose())
                    this.sidebarClose();
            } 
            else
                this.sidebarClose();
        }
    }

    this.sidebarClose = function() {
        if(this.objActive) {
            jQuery('body').removeClass('sidebar-active');
            jQuery('#hbs_sidebar-content').html('');
            CURRENT_SIDEBAR = null;
            if(typeof this.options.afterClose === 'function')
                this.options.afterClose(_self);
            this.objActive = false;
        }
    }

    this.hide = function() {
        jQuery('#hbs_sidebar').removeClass();
        jQuery('body').removeClass('sidebar-active');
    }

    this.show = function() {
        jQuery('#hbs_sidebar').addClass(options.sidebar_class);
        jQuery('body').addClass('sidebar-active');
    }

    this.toggle = function() {
        jQuery('body').toggleClass('sidebar-active');
    }

    this.updateSidebar = function(updatedOptions) {
        _.each(updatedOptions, function(itm, key) {
            _self.options[key] = itm;
        });
        this.render();
    }

	if(typeof this.options.template === 'function') {
		this.render();
	} else {
        throw new Error("HBSSidebar: Template information incorrect");
    }

    jQuery('#hbs_sidebar-close, #hbs_sidebar-overlay').off('click.sidebar');
    jQuery('#hbs_sidebar-close, #hbs_sidebar-overlay').on('click.sidebar',function(e) {
		_self.initiateClose();
	});

    jQuery('body').off('keyup.sidebar');
    jQuery('body').on('keyup.sidebar', function(e) {
        if(e.keyCode == 27 && e.target.tagName != 'input' && e.target.tagName != 'textarea' && jQuery('body').hasClass('sidebar-active'))
            _self.initiateClose();
    });
}

var HBSSideBarInit = function() {
    this.sidebarTemplate = HBSUtils.getTemplate('sidebar');
    jQuery('body').append(this.sidebarTemplate());
};

var CURRENT_SIDEBAR = null;

jQuery(document).ready(function() {
    HBSSideBarInit();
});
