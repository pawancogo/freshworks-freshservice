import { create, attribute, text, visitable, clickable, hasClass } from 'ember-cli-page-object';

export default create({
  visit: visitable('/'),

  tab1: {
    scope: '.tabs__item[href="#tab1"]',
    href: attribute('href'),
    role: attribute('role'),
    isActive: hasClass('active'),
    click: clickable(),
    text: text(),
		isDisabled: hasClass('disabled'),
		ariaSelected: attribute('aria-selected')
  },

  tab2: {
    scope: '.tabs__item[href="#tab2"]',
    href: attribute('href'),
    isActive: hasClass('active'),
    click: clickable(),
    text: text(),
		isDisabled: hasClass('disabled'),
		ariaSelected: attribute('aria-selected')
  }
});
