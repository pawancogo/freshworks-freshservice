/*
  Rail Nav Keyboard Events and Screen Reader related state update handling
*/

var Menubar = function () {

  this.isMenubar = true;

  this.menubarItems = []; // See Menubar init method
  this.firstChars = []; // See Menubar init method

  this.firstItem = null; // See Menubar init method
  this.lastItem = null; // See Menubar init method

  this.hasFocus = false; // See MenubarItem handleFocus, handleBlur
  this.hasHover = false; // See Menubar handleMouseover, handleMouseout

};

Menubar.prototype.unbind =function(){
  if(this.menubarItems){
    this.menubarItems.forEach(function(item){
      item.unbind();
      if(item.popupMenu){
        item.popupMenu.menuitems.forEach(function(subMenuItems){
          subMenuItems.domNode.removeEventListener('keydown',window.handleMenuItemKeydown);
        })
      }
    })

    var allnodes =document.querySelectorAll("#moreBtn a");
    allnodes.forEach(function(curnode){
      curnode.removeEventListener('keydown',window.handleMenuItemKeydown);
      curnode.removeEventListener('keydown',window.handleMenubarItemKeydown);
    });
  }
}

Menubar.prototype.addMenubarItems = function(domNode) {
  var menubarItem, childElement, menuElement, textContent, numItems;
  // Check whether menubarNode is a DOM element
  if (!domNode instanceof Element) {
    throw new TypeError('Menubar Node is not a DOM Element.');
  }

  // Check whether menubarNode has descendant elements
  if (domNode.childElementCount === 0) {
    throw new Error('Node has no element children.');
  }
  elem = domNode.firstElementChild;
   
  while (elem) {
    // For Home (FreshService Icon)
    if(elem.tagName === 'DIV') {
      var elementChild = elem.firstElementChild;
      while(elementChild)
      {
        if(elementChild && elementChild.tagName === 'A') {
          menubarItem = new MenubarItem(elementChild, this);
          menubarItem.init();
          this.menubarItems.push(menubarItem);
          this.firstChars.push('h'); // for Home
        }
        if(document.getElementsByClassName('top_nav_bg expanded').length > 0)
          elementChild = elementChild.nextElementSibling;
        else
          break;
      }
    }

    // For Expand Icon
    else if(elem.tagName === 'BUTTON') {
      menubarItem = new MenubarItem(elem, this);
      menubarItem.init();
      this.menubarItems.push(menubarItem);
      this.firstChars.push("e"); // for Expand
    }

    // For Rest of the menu bar items
    else if(elem.tagName === "NAV") {
      var menuUnorderedListElement = elem.firstElementChild;
      var menuListElement = menuUnorderedListElement.firstElementChild;
      while(menuListElement && !menuListElement.classList.contains("hide"))
      {
        var menuElement = menuListElement.firstElementChild;
        if (menuListElement && menuElement && menuElement.tagName === 'A' && !(menuListElement.id == 'tickets-menu-with-kanban-in-collapsed-view' && (document.getElementsByClassName('top_nav_bg expanded').length > 0))) {
          this.pushItemToMenuBarItems(menubarItem, textContent, menuElement);
        }
        //Special handling for when side nav is expanded & kanban is enabled (Beta)
        if (menuListElement.id == 'tickets-menu-with-kanban-in-expanded-view' && (document.getElementsByClassName('top_nav_bg expanded').length > 0)){
          var ticketMenuChild = menuListElement.getElementsByTagName('li')[0];
          while(ticketMenuChild){
            var menuElement = ticketMenuChild.firstElementChild;
            if (menuElement && menuElement.tagName === 'A') {
              this.pushItemToMenuBarItems(menubarItem, textContent, menuElement);
            }
            ticketMenuChild = ticketMenuChild.nextElementSibling;
          }
        }
        menuListElement = menuListElement.nextElementSibling;
      }
    }
    elem = elem.nextElementSibling;
  }

  // Use populated menuitems array to initialize firstItem and lastItem.
  numItems = this.menubarItems.length;
  if (numItems > 0) {
    this.firstItem = this.menubarItems[0];
    this.lastItem = this.menubarItems[numItems - 1]; //to ignore more button
  }
}

/*
 *   @method Menubar.prototype.pushItemToMenuBarItems
 *
 *   @desc
 *       Adds items into menubar used for setting focus for a11y
 */
Menubar.prototype.pushItemToMenuBarItems = function (menubarItem, textContent, menuElement) {
  menubarItem = new MenubarItem(menuElement, this);
  menubarItem.init();
  this.menubarItems.push(menubarItem);
  textContent = menuElement.textContent.trim();
  this.firstChars.push(textContent.substring(0, 1).toLowerCase());
}

/*
 *   @method Menubar.prototype.init
 *
 *   @desc
 *       Adds ARIA role to the menubar node
 *       Traverse menubar children for A elements to configure each A element as a ARIA menuitem
 *       and populate menuitems array. Initialize firstItem and lastItem properties.
 */
Menubar.prototype.init = function (domNode) {
  if(domNode)
    this.addMenubarItems(domNode);
};

/* FOCUS MANAGEMENT METHODS */

Menubar.prototype.setFocusToItem = function (newItem) {

  var flag = false;

  for (var i = 0; i < this.menubarItems.length; i++) {
    var mbi = this.menubarItems[i];

    if (mbi.domNode === document.activeElement) {
      flag = mbi.domNode.getAttribute('aria-expanded') === 'true';
    }

    if (mbi.popupMenu) {
      mbi.popupMenu.close();
    }
  }

  if(newItem.domNode) {
    newItem.domNode.focus();
    newItem.domNode.ariaCurrent = true;
  }

  if (flag && newItem.popupMenu) {
    newItem.popupMenu.open();
  }
};

Menubar.prototype.setFocusToFirstItem = function (flag) {
  this.setFocusToItem(this.firstItem);
};

Menubar.prototype.setFocusToLastItem = function (flag) {
  this.setFocusToItem(this.lastItem);
};

Menubar.prototype.setFocusToPreviousItem = function (currentItem) {
  var index;

  // If we arrive at the first item, then set the focus to last item
  if (currentItem === this.firstItem) {
    newItem = this.lastItem;
  } else {
    index = this.menubarItems.indexOf(currentItem);
    newItem = this.menubarItems[index - 1];
  }
  this.setFocusToItem(newItem);
};

Menubar.prototype.setFocusToNextItem = function (currentItem) {
  var index;
  // If we arrive at the last item, then set the focus to first item
  if (currentItem === this.lastItem) {
    newItem = this.firstItem;
  } else {
    index = this.menubarItems.indexOf(currentItem);
    newItem = this.menubarItems[index + 1];
  }
  this.setFocusToItem(newItem);
};

Menubar.prototype.setFocusByFirstCharacter = function (currentItem, char) {
  var start, index, char = char.toLowerCase();
  var flag = currentItem.domNode.getAttribute('aria-expanded') === 'true';

  // Get start index for search based on position of currentItem
  start = this.menubarItems.indexOf(currentItem) + 1;
  if (start === this.menubarItems.length) {
    start = 0;
  }

  // Check remaining slots in the menu
  index = this.getIndexFirstChars(start, char);

  // If not found in remaining slots, check from beginning
  if (index === -1) {
    index = this.getIndexFirstChars(0, char);
  }

  // If match was found...
  if (index > -1) {
    this.setFocusToItem(this.menubarItems[index]);
  }
};

Menubar.prototype.getIndexFirstChars = function (startIndex, char) {
  for (var i = startIndex; i < this.firstChars.length; i++) {
    if (char === this.firstChars[i]) {
      return i;
    }
  }
  return -1;
};

Menubar.prototype.triggerMouseClick = function (target) {
  // Create simulated mouse event to mimic the behavior of ATs
  // and let the event handler handleClick do the housekeeping.
  try {
    clickEvent = new MouseEvent('click', {
      'view': window,
      'bubbles': true,
      'cancelable': true
    });
  } catch (err) {
    if (document.createEvent) {
      // DOM Level 3 for IE 9+
      clickEvent = document.createEvent('MouseEvents');
      clickEvent.initEvent('click', true, true);
    }
  }
  target.dispatchEvent(clickEvent);
};
