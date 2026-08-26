function FSAccordian(selector) {
  this.selector = selector;
  this.init();
}

FSAccordian.prototype = (function () {
  var keyCodes = {
    UP: 38,
    DOWN: 40,
    HOME: 36,
    END: 35
  };

  function getNextSibling(elem) {
    var sibling = elem.nextElementSibling;
    while (sibling) {
      if (sibling.querySelector('[aria-expanded]')) return sibling.querySelector('[aria-expanded]');
      sibling = sibling.nextElementSibling
    }
  };

  function getPreviousSibling(elem) {
    var sibling = elem.previousElementSibling;
    while (sibling) {
      if (sibling.querySelector('[aria-expanded]')) return sibling.querySelector('[aria-expanded]');
      sibling = sibling.previousElementSibling
    }
  };

  return {
    init: function () {
      this.events = {
        KEYDOWN: 'keydown'
      };
      this.attachEvents();
    },

    attachEvents: function () {
      var element = document.querySelectorAll(this.selector)[0];
      var buttonElements = element.querySelectorAll('[aria-expanded]');
      buttonElements.forEach(function (buttonElement) {
        buttonElement.removeEventListener(this.events.KEYDOWN, this.keyboardCallback);
        buttonElement.addEventListener(this.events.KEYDOWN, this.keyboardCallback.bind(this, buttonElement.parentElement.parentElement));
      }.bind(this));
    },
    
    keyboardCallback: function (element, event) {
      var parentElement = element.parentElement;
      var firstElement = parentElement.firstElementChild.querySelector('[aria-expanded]');
      var lastElement = parentElement.querySelectorAll('[aria-expanded]');
      lastElement = lastElement[lastElement.length - 1];
      switch (event.keyCode) {
        case keyCodes.DOWN:
          var nextSibling = getNextSibling(element);
          if (nextSibling) {
            nextSibling.focus();
          }
          else {
            firstElement.focus();
          }
          break;
        case keyCodes.UP:
          var previousSibling = getPreviousSibling(element);
          if (previousSibling) {
            previousSibling.focus();
          }
          else {
            lastElement.focus();
          }
          break;
        case keyCodes.HOME:
          firstElement.focus();
          break;
        case keyCodes.END:
          lastElement.focus();
          break;
      }
    }
  }
})();