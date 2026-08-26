
// Polyfill for IE
if(typeof Array.prototype.includes === undefined) {
  Array.prototype.includes = function(elem) {
    return (this.indexOf(elem) >= 0);
  }
}

var NORMAL_KEY_TARGETS = ['input', 'button', 'textarea'];

var KEYS = {
  'ENTER' : 13,
  'DOWN'  : 40,
  'UP'    : 38,
  'ESC'   : 27,
  'TAB'   : 9,
  'SPACE' : 32
}

/*
  A11y Helper Function
  Use: To determine whether to show Focus Indication or not
  Desc: Identifies the keyboard event and if it is not triggered from input elements, 
        then mark the user as keyboard user (add class 'keyboard-user' to body tag).
        Once he uses any click event, we swtich it off (remove class)
*/
var a11yFocusHelper = function() {
  window.A11yFocusHelper = this;
  document.addEventListener('keydown', A11yFocusHelper.verifyKeyEvent, true);
}

a11yFocusHelper.prototype ={
  verifyKeyEvent: function(event) {
    if(!NORMAL_KEY_TARGETS.includes(event.target.tagName.toLowerCase()) || event.keyCode === 9) {
      window.keyboardUser = true;
      document.getElementsByTagName('body')[0].classList.add('keyboard-user');
      document.removeEventListener('keydown', A11yFocusHelper.verifyKeyEvent, true);
      document.addEventListener('mousedown', A11yFocusHelper.verifyMouseEvent, true);
    } 
  },
  
  verifyMouseEvent: function() {
    window.keyboardUser = false;
    document.getElementsByTagName('body')[0].classList.remove('keyboard-user');
    document.addEventListener('keydown', A11yFocusHelper.verifyKeyEvent, true);
    document.removeEventListener('mousedown', A11yFocusHelper.verifyMouseEvent, true);
  }
}

new a11yFocusHelper();

function setAria(dom, prop, value) {
  dom.setAttribute('aria-' + prop, value);
}

function toggleAria(dom, prop) {
  var curr_value = (dom.getAttribute('aria-' + prop) === "true");
  dom.setAttribute('aria-' + prop, !curr_value);
}

Element.prototype.setAria = function(prop, value) {
  setAria(this, prop, value)
};

Element.prototype.toggleAria = function(prop) {
  toggleAria(this, prop)
};
