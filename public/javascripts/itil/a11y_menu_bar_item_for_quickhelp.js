var MenubarItemForQuickHelp = function (domNode, menuObj) {
  MenubarItem.call(this, domNode, menuObj);
}

MenubarItemForQuickHelp.prototype = Object.create(MenubarItem.prototype);

MenubarItemForQuickHelp.prototype.init = function () {
  this.domNode.tabIndex = -1;

  this.domNode.removeEventListener('keydown', window.handleMenubarItemKeydownForQuickHelp);
  window.handleMenubarItemKeydownForQuickHelp = this.handleKeydown.bind(this);
  this.domNode.addEventListener('keydown', window.handleMenubarItemKeydownForQuickHelp);
}

MenubarItemForQuickHelp.prototype.handleKeydown = function (event) {
  event.stopPropagation();

  var tgt = event.currentTarget,
    char = event.key,
    flag = false,
    tabEvent,
    escapeEvent;

  if (document.activeElement !== this.domNode) {
    return;
  }

  function isPrintableCharacter(str) {
    return str.length === 1 && str.match(/\S/);
  }


  switch (event.keyCode) {
    case this.keyCode.SPACE:
    case this.keyCode.RETURN:
      if (this.popupMenu) {
        this.popupMenu.open();
        flag = true;
      }
      else {
        this.menu.triggerMouseClick(tgt);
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
        this.popupMenu.open();
        this.popupMenu.setFocusToFirstItem();
        flag = true;
      }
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
      escapeEvent = true;
      break;

    default:
      if (this.isSingleKeyEvent(event) && isPrintableCharacter(char)) {
        this.menu.setFocusByFirstCharacter(this, char);
        flag = true;
      }
      break;
  }

  // Close the Quick Help Popup Menu
  if (tabEvent || escapeEvent) {
    this.handleTabOrEscapeEvent();
  }

  if (flag) {
    event.stopPropagation();
    event.preventDefault();
  }
};

MenubarItemForQuickHelp.prototype.handleTabOrEscapeEvent = function() {
  var quickHelpContainer = document.getElementById('quick_help_container');
  var quickHelpDropdown = document.querySelectorAll('#quick_help_container .dropdown-menu')[0];
  var quickHelpIcon = document.getElementById('quick_help_icon')

  if (quickHelpContainer.classList.contains('open'))
    quickHelpContainer.classList.remove('open');

  if (!quickHelpDropdown.classList.contains('hide'))
    quickHelpDropdown.classList.add('hide');

  if (quickHelpDropdown.style.display !== 'none')
    quickHelpDropdown.style.display = 'none';
  
  quickHelpIcon.setAttribute('aria-expanded', 'false');
  quickHelpIcon.focus();
}

MenubarItemForQuickHelp.prototype.constructor = MenubarItemForQuickHelp;