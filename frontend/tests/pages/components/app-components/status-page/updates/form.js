import {
	isPresent,
	property,
	text,
	clickable,
	collection,
	fillable,
} from 'ember-cli-page-object';
import NotifySubscribersToggle from 'freshservice/tests/pages/components/app-components/status-page/notify-subscribers-toggle';

export default {
	notifySubscribersToggle: NotifySubscribersToggle,

	privateUpdateToggle: {
		scope: '[data-test-id="private-update-toggle"]',
		isPresent: isPresent(),
		checkbox: {
			scope: '.toggle-switch input[type="checkbox"]',
			isChecked: property('checked'),
		},
		label: {
			scope: '.switch-with-description-title',
			text: text(),
		},
		description: {
			scope: '.switch-with-description-content-sub-title',
			text: text(),
		},
		toggle: {
			scope: '.private-update-toggle',
			isPresent: isPresent(),
			// Click the <label> so the browser fires the native label-for-checkbox
			// behavior, which triggers onChange on the hidden <input type="checkbox">.
			click: clickable('label'),
		},
	},

    status: {
        scope: '[data-test-field-name="statusId"]',
        placeholder: text('.ember-power-select-placeholder'),
        openDropdown: clickable('.ember-power-select-trigger'),
        options: collection('.ember-power-select-option', {
          text: text(),
        }),
        selectedItem: text('.ember-power-select-selected-item'),

    },
    inputMessage: {
        scope: '[data-test-field-name="message"]',
        cannedResponseButton: {
            scope: '.insert-canned-response',
        },
        textareaField: {
            scope: 'textarea',
			fillIn: fillable(),
        },
    },
	postedOn: {
		scope: '[data-test-field-name="postedOn"]',
		time: {
			scope: '.time-picker-wrapper .ember-basic-dropdown',
		},
		selectedTimeLabel: {
			scope: '.time-picker-wrapper .ember-power-select-selected-item',
		},
		timeSearchInput: {
			scope: '.time-picker-wrapper .ember-power-select-search-input',
		},
	},
    cancel: {
        scope: '[data-test-id="post-update-cancel"]'
    },
    submit: {
        scope: '[data-test-id="post-update-submit"]',
        isDisabled: property('disabled')
    },
    cannedResponse: {
        scope: '.modal-canned-response-carousel-container',
      
        responseList: collection('.ui-accordion-list [data-test-id="canned-item"]', {
      
          openButton: {
            scope: '.accordion-header .ui-accordion-header-trigger'
          },
      
          addButton: {
            scope: '.accordion-header .insert-canned-response'
          },
      
          description: {
            text: text('.accordion-panel .description-text')
          }
        })
    }
};