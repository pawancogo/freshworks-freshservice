AppMenu = function (domNode, menuTrigger, itemQuerySelector) {
  Menubar.call(this);
  this.domNode = domNode;
  this.menuTrigger = menuTrigger;
  this.itemQuerySelector = itemQuerySelector || 'a';
  return this.addMenubarItems();
}

AppMenu.prototype = Object.create(Menubar.prototype);

AppMenu.prototype.addMenubarItems = function() {
  var menubarItem, textContent, numItems;
  // Check whether menubarNode is a DOM element
  if (!this.domNode instanceof Element) {
    throw new TypeError(msgPrefix + 'is not a DOM Element.');
  }

  elem = Array.from(this.domNode.querySelectorAll(this.itemQuerySelector));
  elem.forEach(menuElement => {
    menubarItem = new AppMenuItem(menuElement, this);
    menubarItem.init();
    this.menubarItems.push(menubarItem);
    textContent = menuElement.textContent.trim();
    this.firstChars.push(textContent.substring(0, 1).toLowerCase());
  });
  
  // Use populated menuitems array to initialize firstItem and lastItem.
  numItems = this.menubarItems.length;
  if (numItems > 0) {
    this.firstItem = this.menubarItems[0];
    this.lastItem = this.menubarItems[numItems - 1];
    this.firstItem.domNode.tabIndex = 0;
  }

  this.initDefaultFocus();

  return this;
}

AppMenu.prototype.initDefaultFocus = function() {
  this.menuTrigger.addEventListener('click', function() {
    // SetTimeout used for waiting until the dropdown opens
    setTimeout(function() {
      this.firstItem && this.firstItem.domNode && this.firstItem.domNode.focus();
    }.bind(this),100);
  }.bind(this));
}

AppMenu.prototype.constructor = AppMenu;

