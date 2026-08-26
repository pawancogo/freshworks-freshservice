/*Accessibilty handling for Main menu items in rails nav bar */
var MenubarItem = function (domNode, menuObj) {

  this.menu = menuObj;
  this.domNode = domNode;
  this.popupMenu = false;

  this.hasFocus = false;
  this.hasHover = false;

  this.isMenubarItem = true;

  this.keyCode = Object.freeze({
    'TAB': 9,
    'RETURN': 13,
    'ESC': 27,
    'SPACE': 32,
    'PAGEUP': 33,
    'PAGEDOWN': 34,
    'END': 35,
    'HOME': 36,
    'LEFT': 37,
    'UP': 38,
    'RIGHT': 39,
    'DOWN': 40,
    'ENTER': 13
  });
};

MenubarItem.prototype.unbind = function() {
  this.domNode.removeEventListener('keydown', this.handleMenubarItemKeydown);
  this.domNode.removeEventListener('focus', this.handleFocus.bind(this));
  this.popupMenu && this.popupMenu.unbind();
}

MenubarItem.prototype.init = function () {
  this.domNode.tabIndex = 0;

  this.handleMenubarItemKeydown = this.handleKeydown.bind(this);
  this.domNode.addEventListener('keydown', this.handleMenubarItemKeydown);
  this.domNode.removeEventListener('focus', this.handleFocus.bind(this));
  this.domNode.addEventListener('focus', this.handleFocus.bind(this));
  this.domNode.removeEventListener('focus', this.handleFocus.bind(this));
  this.domNode.addEventListener('blur', this.handleBlur.bind(this));

  // Initialize pop up menus
  var nextElement = this.domNode.nextElementSibling;

  if (nextElement && nextElement.tagName === 'UL') {
    this.domNode.ariaExpanded = false;
    this.popupMenu = new PopupMenu(nextElement, this);
    this.popupMenu.init();
  }

};

MenubarItem.prototype.handleKeydown = function (event) {
  event.stopPropagation();


  var target = event.currentTarget,
    char = event.key,
    flag = false,
    clickEvent,
    tabEvent,
    fsIconFocus;

  function isPrintableCharacter(str) {
    return str.length === 1 && str.match(/\S/);
  }

  switch (event.keyCode) {
    case this.keyCode.SPACE:
    case this.keyCode.RETURN:
      if (this.popupMenu) {
        this.domNode.ariaExpanded = true;
        this.popupMenu.open();
        this.popupMenu.setFocusToFirstItem();
        flag = true;
        this.createCustomOpenEvent();
      }
      break;

    case this.keyCode.UP:
      this.menu.setFocusToPreviousItem(this);
      flag = true;
      break;

    case this.keyCode.DOWN:
      this.menu.setFocusToNextItem(this);
      flag = true;
      break;

    case this.keyCode.RIGHT:
      if (this.popupMenu) {
        this.domNode.ariaExpanded = true;
        this.popupMenu.open();
        this.popupMenu.setFocusToFirstItem();
      }
      flag = true;
      break;

    case this.keyCode.HOME:
    case this.keyCode.PAGEUP:
      this.menu.setFocusToFirstItem();
      flag = true;
      break;

    case this.keyCode.END:
    case this.keyCode.PAGEDOWN:
      this.menu.setFocusToLastItem();
      flag = true;
      break;

    case this.keyCode.TAB:
      if (this.popupMenu) {
        this.popupMenu.close(true);
      }
      tabEvent = true;
      break;

    case this.keyCode.ESC:
      if (this.popupMenu) {
        this.popupMenu.close(true);
      }
      break;

    default:
      if (!event.metaKey && isPrintableCharacter(char)) {
        this.menu.setFocusByFirstCharacter(this, char);
        flag = true;
      }
      break;
  }

  // Remove the focus out of sidebar
  if (fsIconFocus) {
    return;
  }

  if (!tabEvent && flag) {
    event.stopPropagation();
    event.preventDefault();
  }

};

MenubarItem.prototype.setExpanded = function (value) {
  if (value) {
    this.domNode.setAttribute('aria-expanded', 'true');
  } else {
    this.domNode.setAttribute('aria-expanded', 'false');
  }
};

MenubarItem.prototype.handleFocus = function (event) {
  this.menu.hasFocus = true;
};

MenubarItem.prototype.handleBlur = function (event) {
  this.menu.hasFocus = false;
};

MenubarItem.prototype.handleMouseover = function (event) {
  this.hasHover = true;
  if (this.popupMenu) {
    this.popupMenu.open();
  }
};

MenubarItem.prototype.handleMouseout = function (event) {
  this.hasHover = false;
  if (this.popupMenu) {
    setTimeout(this.popupMenu.close.bind(this.popupMenu, false), 300);
  }
};

MenubarItem.prototype.findNextTabStop = function (el) {
  var universe = document.querySelectorAll('input, button, select, textarea, a[href]');
  var list = [...universe].filter((item) => {return item.tabIndex > "0"});
  var index = list.indexOf(el);
  return list[index + 1] || list[0];
}

MenubarItem.prototype.isSingleKeyEvent = function(event) {
  return !(event.altKey || event.ctrlKey || event.metaKey || event.shiftKey);
}

// Currently used only for bottom Apps in side_nav_utils
MenubarItem.prototype.createCustomOpenEvent = function() {
  if(document.createEvent) {
    var newEvent = new CustomEvent('popupOpenedViaKeyboard');
    this.domNode.dispatchEvent(newEvent);
  }
}