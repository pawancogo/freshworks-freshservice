/*
  * Handles Open / Close of menu items in headers.
  * Uses plain javascript without jQuery
  * As per the standards mentioned in https://www.w3.org/TR/wai-aria-practices-1.1/#menu
  * Includes 
    - Main Nav bar (In Left Side)
    - Request Button Dropdown
    - User Dropdown
*/

var AppMenu = null;

function AppMenuActions(selector, changeFn) {
  var _self = this;
  this.changeFn = changeFn;
  
  document.querySelectorAll(selector).forEach(function(elem) {
    document.getElementById(elem.getAttribute('menu-target')).style.display = "none";
    elem.setAttribute('aria-expanded', false);      // Set closed status for screen readers
    elem.addEventListener('click', function() {
      _self.init(this);
    });
  });
}


AppMenuActions.prototype = {

  init: function(trigger) {
    this.targetId = trigger.getAttribute('menu-target');
    this.target = "#" + this.targetId;
    this.targetElement = document.getElementById(this.targetId);
    this.trigger = trigger;
    this.labelElem = (trigger.id.length) ? document.querySelector('label[for="' + trigger.id + '"]') : null;
  
    if(AppMenu) {
      AppMenu.closeMenu();
    }
    window['AppMenu'] = this;
  
    this.events = {
      CLICK: 'click',
      KEYDOWN: 'keydown'
    };
  
    this.initMenu();
  },

  // Opens and Closes Menu when initialized
  initMenu: function () {
    AppMenu.targetElement.classList.toggle('open');

    if(AppMenu.isOpen()) {
      AppMenu.trigger.setAttribute('aria-expanded', true);
      AppMenu.trigger.classList.add('active');
      AppMenu.targetElement.style.display = 'block';
      AppMenu.targetElement.getElementsByTagName('a')[0].focus();
      AppMenu.initSelectable();
      setTimeout(AppMenu.attachEventsOnOpen, 0);
    }
    else {
      AppMenu.hideMenu();
    }
  },

  initSelectable: function() {
    if(this.trigger.classList.contains('selectable')) {
      AppMenu.targetElement.querySelectorAll('[role="menuitem"], [role="option"]').forEach(function(item) {
        item.addEventListener(AppMenu.events.CLICK, AppMenu.select, true);
      });
    }
  },

  select: function(event) {
    event.preventDefault();

    AppMenu.targetElement.querySelectorAll('[role="menuitem"], [role="option"]').forEach(function(item) {
      item.setAttribute('selected', false);
      item.setAttribute('aria-selected', false);
      item.classList.remove('selected');
      item.removeEventListener(AppMenu.events.CLICK, AppMenu.select, true);
    });

    event.currentTarget.setAttribute('aria-selected', true);
    event.currentTarget.setAttribute('selected', true);
    event.currentTarget.classList.remove('selected');
    AppMenu.trigger.innerText = event.currentTarget.innerText.trim();

    if(typeof AppMenu.changeFn === 'function')
      AppMenu.changeFn(event);
    
    AppMenu.closeMenu(AppMenu.target);
  },

  // Returns boolean - Check if the Menu is open or not
  isOpen: function() {
    return AppMenu.targetElement.classList.contains('open');
  },

  // Attach mouse click and keyboard event functions
  attachEventsOnOpen: function() {
    document.addEventListener(AppMenu.events.CLICK, AppMenu.closeOnClick, true);
    document.addEventListener(AppMenu.events.KEYDOWN, AppMenu.keyEvents, true);
    AppMenu.triggerFSMenuEvent('MENUOPEN');
  },

  // Triggers FS Menu Events
  triggerFSMenuEvent: function(eventType) {
    triggerFSEvent({
      event: FSEVENTS[eventType],
      element: AppMenu.trigger
    });
  },
  
  /* 
    * Event Listener: Click
    * On Clicking outside menu, triggers closing the menu
  */
  closeOnClick: function(e) {
    var elem = e.target;

    // Checks upto three levels
    if(
        (elem === AppMenu.trigger) || 
        (elem.parentElement === AppMenu.trigger) ||
        (elem.parentElement.parentElement === AppMenu.trigger) ||
        (elem === AppMenu.labelElem)
      ) {
      e.preventDefault();
      e.stopImmediatePropagation();
    }
    
    if (
      !(AppMenu.trigger.classList.contains('selectable') &&
      (elem.getAttribute('role') === 'menuitem' || elem.getAttribute('role') === 'option') || e.target.closest(".dropdown-menu")) ) {
        if(elem.parentElement.getAttribute('role') === 'menuitem')
          elem = elem.parentElement;
        var parent = elem.parentElement;
        var menuitems = parent && parent.querySelectorAll('[role="menuitem"]');
        if(menuitems) {
          for(var i=0; i<menuitems.length; i++) {
            menuitems[i].removeAttribute('aria-current');
          }
        }
        elem.setAttribute('aria-current', true);
        AppMenu.closeMenu(AppMenu.target);
      }
  },

  /* 
    * Event Listener: Keyboard events (Keydown)
    * Handles arrow key navigations, closing on 'esc' and Tabbing out
  */
  keyEvents: function(e) {
    switch(e.keyCode) {
      // Down Arrow navigation on Menu Items
      case 40:
      case 39:
        if(AppMenu.verifyMenuItem(document.activeElement)) {
          var nextElem = document.activeElement.nextElementSibling;
          if(!nextElem && document.activeElement.parentElement.getAttribute('role') === 'group' && document.activeElement.parentElement.nextElementSibling) {
            nextElem = document.activeElement.parentElement.nextElementSibling.querySelector('a');
          }
          (nextElem) ? nextElem.focus() : AppMenu.targetElement.querySelector('a').focus();
          e.preventDefault();
        }
        break;

      // Up Arrow navigation on Menu Items
      case 38:
      case 37:
        if(AppMenu.verifyMenuItem(document.activeElement)) {
          var prevElem = document.activeElement.previousElementSibling;
          if(!prevElem && document.activeElement.parentElement.getAttribute('role') === 'group' && document.activeElement.parentElement.previousElementSibling) {
            prevElem = document.activeElement.parentElement.previousElementSibling.querySelector('a:last-child');
          }
          if(prevElem) {
            prevElem.focus();
          }
          else {
            var groupLast = AppMenu.targetElement.querySelector('[role="group"]:last-child');
            if(groupLast) {
              groupLast.querySelector('a:last-child').focus();
            }
            else {
              AppMenu.targetElement.querySelector('a:last-child').focus();
            }
          }
          e.preventDefault();
        }
        break;

      // On Tab focus moves out, close the current menu
      case 9:
        setTimeout(AppMenu.verifyTabbedElem, 0);
        break;

      // Close Menu on Esc 
      case 27:
        AppMenu.trigger.focus();  
        AppMenu.closeMenu();
        break;
    }
  },

  // Verifies the Current Focus for a menuitem. If not closes the menu
  verifyTabbedElem: function() {
    AppMenu.verifyMenuItem(document.activeElement) || AppMenu.closeMenu();
  },

  /*
    * @param: DOM Element
    * @return type: Boolean
    * Identifies of the element is part of a menu item
  */
  verifyMenuItem: function(targetElement) {
    return (
      targetElement.getAttribute('role') === 'menuitem' || targetElement.getAttribute('role') === 'option' || 
      targetElement.parentElement.getAttribute('role') === 'menuitem' || targetElement.parentElement.getAttribute('role') === 'option' ||
      targetElement.closest(".dropdown-menu")
    );
  },

  // Remove Attached events on closing menu
  stopListening: function() {
    document.removeEventListener(AppMenu.events.CLICK, AppMenu.closeOnClick, true);
    document.removeEventListener(AppMenu.events.KEYDOWN, AppMenu.keyEvents, true);
  },

  // Hides the menu providing time for close animation
  hideMenu: function() {
    AppMenu.targetElement.classList.remove('open');
    AppMenu.trigger.classList.remove('active');
    AppMenu.trigger.setAttribute('aria-expanded', false);

    // Assiging element in a new variable, 
    // as AppMenu will be null when timeout function executes
    var targetElement = document.getElementById(AppMenu.targetId);
    setTimeout(function() {
      targetElement.style.display = 'none';
    }, 200);
  },

  // Closes Menu Items
  closeMenu: function() {
    AppMenu.hideMenu();
    AppMenu.stopListening();
    AppMenu.triggerFSMenuEvent('MENUCLOSE');

    window.AppMenu = null;
  }

}


