var AppMenuItemEvents = {};
var AppMenuItem = function (domNode, menuObj) {
  MenubarItem.call(this, domNode, menuObj);
}

AppMenuItem.prototype = Object.create(MenubarItem.prototype);

AppMenuItem.prototype.init = function () {
  this.domNode.tabIndex = -1;

  this.domNode.removeEventListener('keydown', AppMenuItemEvents[this.domNode]);
  AppMenuItemEvents[this.domNode] = this.handleKeydown.bind(this)
  this.domNode.addEventListener('keydown', AppMenuItemEvents[this.domNode]);
  this.domNode.removeEventListener('focus', this.handleFocus.bind(this));
  this.domNode.addEventListener('focus', this.handleFocus.bind(this));
  this.domNode.removeEventListener('blur', this.handleBlur.bind(this));
  this.domNode.addEventListener('blur', this.handleBlur.bind(this));
}

AppMenuItem.prototype.handleKeydown = function (event) {
  event.stopPropagation();

  var tgt = event.currentTarget,
    char = event.key,
    flag = false,
    tabEvent,
    escapeEvent;

  function isPrintableCharacter(str) {
    return str.length === 1 && str.match(/\S/);
  }


  switch (event.keyCode) {
    case this.keyCode.SPACE:
    case this.keyCode.RETURN:
      this.menu.triggerMouseClick(tgt);
      break;

    case this.keyCode.LEFT:
    case this.keyCode.UP:
      this.menu.setFocusToPreviousItem(this);
      flag = true;
      break;

    case this.keyCode.RIGHT:
    case this.keyCode.DOWN:
      this.menu.setFocusToNextItem(this);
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
      if (event.shiftKey) {
        if (this.domNode === this.menu.firstItem.domNode)
          tabEvent = true;
        else
          this.menu.setFocusToPreviousItem(this);
      }
      else {
        if (this.domNode === this.menu.lastItem.domNode)
          tabEvent = true;
        else
          this.menu.setFocusToNextItem(this);
      }

      flag = true;
      break;

    case this.keyCode.ESC:
      if (this.popupMenu)
        this.popupMenu.close(true);
      escapeEvent = true;
      break;

    default:
      if (isPrintableCharacter(char)) {
        this.menu.setFocusByFirstCharacter(this, char);
        flag = true;
      }
      break;
  }

  // Close the Newlist Popup Menu
  if (tabEvent || escapeEvent) {
    var dropdownContainer = this.menu.menuTrigger.parentNode;
    var dropdown = this.menu.domNode;
    
    if (dropdownContainer.classList.contains('open'))
      dropdownContainer.classList.remove('open');

    if (dropdown.style.display !== 'none')
      dropdown.style.display = 'none';
    
    this.menu.menuTrigger.setAttribute('aria-expanded', 'false');
    this.menu.menuTrigger.focus();
  }

  if (flag) {
    event.stopPropagation();
    event.preventDefault();
  }
};

AppMenuItem.prototype.handleFocus = function (event) {
  this.menu.hasFocus = true;
};

AppMenuItem.prototype.handleBlur = function (event) {
  this.menu.hasFocus = false;
};

AppMenuItem.prototype.constructor = AppMenuItem;