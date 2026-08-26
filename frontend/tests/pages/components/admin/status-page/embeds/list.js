import {
	attribute,
	collection,
  create
} from 'ember-cli-page-object';

export default create({
	scope: '.embeds-list-wrapper',
	newLink: {
		scope: '[data-test-id="embeds-new-link"]',
		icon: {
			scope: '.ember-svg'
		}
	},
	newLinkDisabled: {
		scope: '[data-test-id="embeds-new-link-disabled"]'
	},
	emptyState: {
		scope: '.empty-states',
		image: {
			scope: '.empty-state-img img',
			url: attribute('src')
		},
		message: {
			scope: '.empty-message'
		},
		newLink: {
			scope: '.embeds-new-link'
		}
	},
	list: collection('[data-test-id="embeds-list-item"]', {
		name: {
			scope: '[data-test-id="embed-name"]'
		},
		createdDetails: {
			scope: '.embed-item-created'
		},
		copyCode: {
			scope: '.copy-btn',
			clipboardText: attribute('data-clipboard-text')
		},
		options: {
			scope: '.ember-basic-dropdown',
			trigger: {
				scope: '.ember-basic-dropdown-trigger button',
			},
			editLink: {
				scope: '[data-test-id="embeds-edit-link"]',
				href: attribute('href')
			},
			deleteButton: {
				scope: '[data-test-id="embeds-delete-button"]'
			}
		}
	})
});
