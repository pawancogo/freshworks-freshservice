import { modifier } from 'ember-modifier';

export default modifier(function autofocus(element, [selector = 'input:not([disabled])']) {
  const childElement = element.querySelector(selector);

  if (childElement) {
    childElement.focus({
      preventScroll: true
    });
  } else {
    element.focus({
      preventScroll: true
    });
  }
});
