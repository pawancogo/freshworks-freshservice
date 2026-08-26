import { clickable, create, isVisible, text } from 'ember-cli-page-object';

export default create({
	openFilter: clickable('.menu-trigger'),
	selectedFilter: text('.filter-name'),
	modalExists: isVisible('.menu-list-container')
});
