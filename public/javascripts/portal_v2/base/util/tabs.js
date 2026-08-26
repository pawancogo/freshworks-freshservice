function PortalTabs(options) {
  
  this.tablist = document.querySelectorAll('[role="tablist"]')[0];
  
  this.tabs = document.querySelectorAll((options && options.tabSelector) || "[role='tab']");
  this.panels = document.querySelectorAll((options && options.panelSelector) || "[role='tabpanel']");
  this.keys = portalUtils.KEYS;

  // Add or subtract depending on key pressed
  this.direction = {
    37: -1,
    38: -1,
    39: 1,
    40: 1
  };

};

PortalTabs.prototype = {  

  init: function(){
    for (i = 0; i < this.tabs.length; ++i) {
      this.addListeners(i);
    }
  },

  addListeners: function(index) {
    var _self = this;
    jQuery(_self.tabs[index]).on('click', function(e){
      _self.clickEventListener(e);
    }).on('keyup', function(e){
      _self.keyupEventListener(e);
    }).on('keydown', function(e){
      _self.keydownEventListener(e);
    });
    _self.tabs[index].index = index;
    
  },

  // When a tab is clicked, activateTab is fired to activate it
  clickEventListener: function(event) {
    var tab = event.target;
    this.activateTab(tab, false);
  },

  // Handle keydown on tabs
  keydownEventListener: function(event) {
    var key = event.keyCode;

    switch (key) {
      case this.keys.END:
        event.preventDefault();
        this.focusLastTab();
        break;
      case this.keys.HOME:
        event.preventDefault();
        this.focusFirstTab();
        break;
      case this.keys.UP:
      case this.keys.DOWN:
        this.determineOrientation(event);
        break;
    };
  },

  // Handle keyup on tabs
  keyupEventListener: function(event) {
    var key = event.keyCode;

    switch (key) {
      case this.keys.LEFT:
      case this.keys.RIGHT:
        this.determineOrientation(event);
        break;
      case this.keys.ENTER:
      case this.keys.SPACE:
        this.activateTab(event.target);
        break;
    };
  },

  // When a tablist’s aria-orientation is set to vertical,
  // only up and down arrow should function.
  // In all other cases only left and right arrow function.
  determineOrientation: function(event) {
    var key = event.keyCode;
    var vertical = this.tablist.getAttribute('aria-orientation') == 'vertical';
    var proceed = false;

    if (vertical) {
      if (key === this.keys.UP || key === this.keys.DOWN) {
        event.preventDefault();
        proceed = true;
      };
    }
    else {
      if (key === this.keys.LEFT || key === this.keys.RIGHT) {
        proceed = true;
      };
    };

    if (proceed) {
      this.switchTabOnArrowPress(event);
    };
  },

  // Either focus the next, previous, first, or last tab
  // depending on key pressed
  switchTabOnArrowPress: function(event) {
    var pressed = event.keyCode;

    if (this.direction[pressed]) {
      var target = event.target;
      if (target.index !== undefined) {
        if (this.tabs[target.index + this.direction[pressed]]) {
          this.tabs[target.index + this.direction[pressed]].focus();
        }
        else if (pressed === this.keys.LEFT || pressed === this.keys.UP) {
          this.focusLastTab();
        }
        else if (pressed === this.keys.RIGHT || pressed == this.keys.DOWN) {
          this.focusFirstTab();
        };
      };
    };
  },

  // Activates any given tab panel
  activateTab: function(tab, setFocus) {
    setFocus = setFocus || true;
    this.deactivateTabs();
    tab.removeAttribute('tabindex');
    tab.setAttribute('aria-selected', 'true');
    var controls = tab.getAttribute('aria-controls');
    document.getElementById(controls).classList.add('active');
    if (setFocus) {
      tab.focus();
    };
  },

  // Deactivate all tabs and tab panels
  deactivateTabs: function() {
    for (t = 0; t < this.tabs.length; t++) {
      this.tabs[t].setAttribute('tabindex', '-1');
      this.tabs[t].setAttribute('aria-selected', 'false');
    };

    for (p = 0; p < this.panels.length; p++) {
      this.panels[p].classList.remove('active');
    };
  },

  focusFirstTab: function() {
    this.tabs[0].focus();
  },

  focusLastTab: function() {
    this.tabs[this.tabs.length - 1].focus();
  }

}
