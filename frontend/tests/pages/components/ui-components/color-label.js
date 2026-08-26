import { create, text, attribute } from 'ember-cli-page-object';

export default create({
    scope: '.color-label-wrapper',
    textLabel: text('.text-label'),
    class: attribute('class'),
    colorLabel: {
      scope: '.color-label',
      backgroundColor: attribute('style'),
    },
});