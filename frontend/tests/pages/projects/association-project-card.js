import { create, collection, clickable, isPresent, attribute } from 'ember-cli-page-object';

export default create({
	isCardPresent: isPresent('.association-card.project--association-card'),
	taskCard: {
		taskLink: attribute('href', '.item--link', { scope: '.item--title'}),
		projectLink: attribute('href', '.item--link', { scope: '.item--details'}),
	},

	projectCard: {
		link: attribute('href', '.item--link', { scope: '.item--title'}),
	}
});

export const AssociationsProject = create({
	cards: collection('.association-card.project--association-card', {
		isRemoveAssociationBtnPresent: isPresent('[data-test-id="remove-item"]'),
		removeAssociationBtnClick: clickable('[data-test-id="remove-item"]')
	}),
	deassociateModal: {
		isPresent: isPresent('.detach-confirm-modal'),
		confirmBtnClick: clickable('[data-test-id="modal-submit"]', { scope: '.detach-confirm-modal' }),
		cancelBtnClick: clickable('[data-test-id="modal-cancel"]', { scope: '.detach-confirm-modal' }),
		itemLink: attribute('href', '.entity-link', { scope: '.detach-association-wrapper'}),
	}
});
