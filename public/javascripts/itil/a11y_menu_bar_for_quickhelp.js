MenubarForQuickHelp = function (domNode, controllerObj) {
  Menubar.call(this);
}

MenubarForQuickHelp.prototype = Object.create(Menubar.prototype);

MenubarForQuickHelp.prototype.addMenubarItems = function(domNode) {
  this.initContactUsSlider(domNode)

  var menubarItem, childElement, menuElement, textContent, numItems;
  // Check whether menubarNode is a DOM element
  if (!domNode instanceof Element) {
    throw new TypeError(msgPrefix + 'is not a DOM Element.');
  }

  elem = Array.from(domNode.querySelectorAll('[role="menuitem"]'));
  elem.forEach(menuElement => {
      menubarItem = new MenubarItemForQuickHelp(menuElement, this);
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

}

MenubarForQuickHelp.prototype.initContactUsSlider = function(domNode) {

  domNode.removeEventListener('blur', this.handleBlur.bind(this));
  domNode.addEventListener('blur', this.handleBlur.bind(this));

  var backBtn = domNode.querySelector('#quick_help_container .back_to_quick_menu');
  backBtn.addEventListener('keydown', this.contactKeydown.bind(this));
}

MenubarForQuickHelp.prototype.contactKeydown = function (event) {
  if (event.key === 'Tab') {
    event.preventDefault();
    document.getElementById('quick_help_container').click();
    document.getElementById('quick_help_icon').focus();
    this.closeContactUs();
  }
}

MenubarForQuickHelp.prototype.closeContactUs = function () {
  var contactUsDetails = document.querySelectorAll("#quick_help_container .contact_us_details")[0];
  if (contactUsDetails.classList.contains('hide')) {
    document.querySelector("#quick_help_container .back_to_quick_menu").click();
    return;
  }
}

MenubarForQuickHelp.prototype.handleBlur = function (event) {
  this.hasFocus = false;
  // Special case - when focus is on Contact Us and then user clicks on the body, 
  // need to reset the focus to quick help button

  var contactUsBackToMenu = document.querySelectorAll("#quick_help_container .back_to_quick_menu")[0];
  if (event.target === contactUsBackToMenu && event.relatedTarget === null) {
    this.closeContactUs();
  }
};

MenubarForQuickHelp.prototype.constructor = MenubarForQuickHelp;

