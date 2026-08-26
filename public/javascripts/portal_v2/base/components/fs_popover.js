/**
 * create an popover, and accept following parameters
 * template -  inner html template for popover
 * triggerId - element id, on that this popover is being opened
 * targetId - element id, where this popover is being attached 
 * className - style class for the popover
 * afterClose - callback method to be called, once the popover is closed
 * 
 * for example: 
 * new FsPopover({ 
    template: `<section>
      <h2> Sample popup </h2> 
      <ul>
        <li>One</li>
        <li>Two</li>
        <li>Three</li>
      </ul>
    </section>`,
    targetId: 'add-cc-popover-target', 
    triggerId: 'add_cc_popup_trigger',
    className: 'add-cc-popover',
    afterClose: this.afterClosePopover.bind(this)
  })
 */
var FsPopover = function (options) {
  if (options) {
    this.template = options.template;
    this.triggerId = options.triggerId;
    this.targetId = options.targetId;
    this.target = document.getElementById(this.targetId);
    this.className = options.className || '';
    this.windowPaddingOffset = options.windowPaddingOffset || 0;
    this.afterClose = options.afterClose || function() { };
    this.init();
  }
}

FsPopover.prototype.constructor = FsPopover;

FsPopover.prototype.init = function() {
  if(this.target) {
    this.popover  = document.createElement('div');
    this.popover.classList.add('fs-portal-popover', this.className);
    this.popover.style = 'position:absolute';
    this.popover.setAttribute('id', 'fs-portal-popover');
    this.popover.innerHTML = this.template;
    this.target.appendChild(this.popover);
    this.isOpen = true;
    //create an element in the popover, to control focusable, to close popover for keyboard user 
    this.appendLastFocuableElem();
    setTimeout(this.attachEvents.bind(this), 0);
    // initial position
    this.calculatePosition();
  }
}

FsPopover.prototype.appendLastFocuableElem = function() {
  var popover = document.getElementById('fs-portal-popover');
  let srFocusableEle = document.createElement('span');
  srFocusableEle.setAttribute('id', 'fs-portal-popover-sr-focusable-ele');
  srFocusableEle.setAttribute('tabindex', '0');
  srFocusableEle.classList.add('sr-only');
  popover.appendChild(srFocusableEle);
}

FsPopover.prototype.attachEvents = function() {
  // click outside event
  this.clickoutsideHandlerFn = this.clickoutsideHandler.bind(this);
  document.addEventListener('click', this.clickoutsideHandlerFn, true);

  // keydown event for tab and esc
  this.keyupHanderFn = this.keyupHanderFn.bind(this);
  document.addEventListener('keyup', this.keyupHanderFn);

  // window resize event for popover position
  this.resizeHandlerFn = this.resizeHandler.bind(this);
  window.addEventListener('resize', this.resizeHandlerFn);
}

FsPopover.prototype.deattachEvents = function() {
  document.removeEventListener('click', this.clickoutsideHandlerFn, true);
  document.removeEventListener('keyup', this.keyupHanderFn);
  window.removeEventListener('resize', this.resizeHandlerFn);
}


// event handlers
FsPopover.prototype.clickoutsideHandler = function(event) {
  let ele = event.target.closest('#fs-portal-popover')
  if(!ele) {
   this.close();
  }
}

FsPopover.prototype.keyupHanderFn = function(event) {
  switch(event.key) {
    case 'Tab':
      setTimeout(this.isFocusWithinPopup.bind(this), 0)
      break;
    case 'Escape':
      this.close();
      break;
  }
}

FsPopover.prototype.resizeHandler = function() {
  this.calculatePosition();
}


FsPopover.prototype.calculatePosition = function () {
  let computedStyle = { position: 'absolute'};
  if(this.target) {
    var popoverEle  = document.getElementById('fs-portal-popover');
    var targetClientRect = this.target.getBoundingClientRect();
    var popoverClientRect = popoverEle.getBoundingClientRect();
    
    if((targetClientRect.left + popoverClientRect.width > window.innerWidth - this.windowPaddingOffset) && targetClientRect.right > popoverClientRect.width + this.windowPaddingOffset) {
      computedStyle.right = 0;
    } else if(window.innerWidth - this.windowPaddingOffset > targetClientRect.left + popoverClientRect.width) {
      computedStyle.left = 0;
    } else {
      var left = this.windowPaddingOffset - targetClientRect.left;
      computedStyle.left = left + 'px';
    }
    popoverEle.style = Object.entries(computedStyle).map((styleAttr) => {
      return styleAttr[0] + ':' + styleAttr[1];
    }).join(';');
  }
}

FsPopover.prototype.close = function() {
  let self = this;
  if(self.isOpen) {
    self.target.removeChild(self.popover);
    self.isOpen = false;
    // deattach all events on popover close
    self.deattachEvents();
    self.afterClose();
  }
}

FsPopover.prototype.isFocusWithinPopup = function() {
  let self = this;
  let activeElement = document.activeElement;
  if(activeElement && activeElement.closest('#fs-portal-popover-sr-focusable-ele')) {
    self.close();
    // set focus back to popover, trigger element
    document.getElementById(this.triggerId).focus();
  }
}
