import { clickable, create, isVisible, collection, count, fillable, triggerable, property, attribute, text } from 'ember-cli-page-object';
import { find } from '@ember/test-helpers';

export default create({
		copyFromParent: clickable('#captureParentTicketDetails'),
		isVisible: isVisible('[data-test-id="associations-tab-container"]'),
		emptyStateVisible: isVisible('.empty-tab-content-list-section'),
		emptyStateInModalVisible: isVisible('.ember-modal-side .empty-states'),
		dropdown: {
			isVisible: isVisible('[data-test-id="associations-dropdown-container"]'),
			open: clickable('[data-test-id="associations-dropdown-container"] .ember-basic-dropdown-trigger'),
			itemsCount: count('.btn-list-item:not(.disabled)'),
			entities: collection('.btn-list-item', {
				openAssociationModalForEntity: clickable(this),
				classNames: attribute('class', this),
			})
		},
		currentlyAssociated: {
			cardCount: count('.association-card'),
			cards: collection('[data-test-id="associations-container"] li', {
				detachItem: clickable('[data-test-id="remove-item"]'),
				hasDetachItem: isVisible('[data-test-id="remove-item"]'),
				statusText: text('.item--stats-detail .item--status .item--stats-value'),
				priorityText: text('.item--stats-detail .item--priority .item--stats-value .priority-value'),
				itemLabel: text('.item--title-text'),
				itemLink: attribute('href', '.item--link'),
			}),
			detachModalVisible: isVisible('.detach-confirm-modal'),
			detach: clickable('.detach-confirm-modal .btn-primary'),
			selectedCheckboxCount: count('.association-link-table .ui-component-check-box [data-test-id="input-checkbox"]')
		},
		createEntityAndLink: clickable('.form-submit-btn'),
		createProjectAndLink: clickable('[data-test-id="project-form-submit"]'),
		modals: {
			close: clickable('[data-test-id="new-change-cancel"]'),
			problemModalVisible: isVisible('.association-modal-problem'),
			changeModalVisible: isVisible('.association-modal-change'),
			projectModalVisible: isVisible('.association-modal-project'),
			projectTaskModalVisible: isVisible('.association-modal-project-task'),
			poModalVisible: isVisible('.association-modal-purchase_order'),
			blackoutWindowWarnPopUpVisible: isVisible('[data-test-id="association-modal-confirmation"]')
		},
		confirmationPopUpSubmit: clickable('[data-test-id="association-modal-confirmation"] [data-test-id="association-confirmation-submit"]'),
		confirmationPopUpCancel: clickable('[data-test-id="association-modal-confirmation"] [data-test-id="association-confirmation-cancel"]'),
		changeToExistingEntitiesSection: clickable('[data-test-id="test-rd-existing-tickets"]'),
		selectFirstResult: clickable('[data-test-id="test-association-link-btn"]', { at: 0 }),
		linkExistingEntity: clickable('.association-form-footer .btn-primary'),
		cancelExistingSideModal: clickable('.association-form-footer .btn'),
		associateCheckBoxes: collection('.association-link-table .ui-component-check-box input', {
			select: clickable(this),
			selected: property('checked', this),
			disabled: property('disabled', this)
		}),
		selectAll: clickable('#ui-component-check-box-input'),
		isSelectAllVisible: isVisible('#ui-component-check-box-input'),
		searchInput:	fillable('[data-test-id="test-existing-search-bar"]'),
		searchInputTrigger: triggerable('keydown', '[data-test-id="test-existing-search-bar"]'),
		viewMoreAssociations: clickable('[data-test-id="test-view-more-associations"]'),
		scrollInfinityLoaderInView: () => find('.infinity-loader').scrollIntoView(),

		fillCustomTextField: fillable('[data-test-field-name="customFields.custom_text_field"] input'),
		fillCustomParaField: fillable('[data-test-field-name="customFields.custom_paragraph"] textarea'),
		toggleCustomCheckboxField: clickable('[data-test-field-name="customFields.custom_checkbox_field"] input'),
		selectedChipSetCount: count('.chip-list-wrapper .chip-cell'),
		expandChipSetList: clickable('.chip-list-wrapper .show-more-button'),
		expandChipSetVisible: isVisible('.chip-list-wrapper .show-more-button'),
		moreChipSetListText: text('.chip-list-wrapper .show-more-button'),
		fillCfTextField: fillable('[data-test-field-name="customFields.custom_text"] input'),
		fillCfParaField: fillable('[data-test-field-name="customFields.custom_paragraph"] textarea'),
		toggleCfCheckboxField: clickable('[data-test-field-name="customFields.custom_checkbox"] input'),
		freddySuggestions: {
			scope: '.module-freddy-suggestions',
			initiatingChanges: collection('[data-test-id="card-item"]', {
				info: {
					scope: '.card-item-info',
					subject: {
						scope: '.subject-text'
					}
				}
			})
		}
 })
