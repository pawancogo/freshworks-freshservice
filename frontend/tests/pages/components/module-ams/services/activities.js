import {
	create,
	count,
	isPresent,
	isVisible,
	isHidden,
	triggerable,
	text,
	collection,
	clickable
} from "ember-cli-page-object";
import { triggerEvent } from '@ember/test-helpers';

// Selectors
const SELECTORS = {
	ACTIVITIES_EMPTY: ".timeline-container .empty-container",
	ACTIVITIES_ENTRY: ".activity-entry",
	LAZY_LOADER       : '.infinity-loader .load-spinner',
	MAIN_CONTAINER    : '.itom_service_activities'
}

export default create({
	isEmpty							: isPresent(SELECTORS.ACTIVITIES_EMPTY),
	numEntries					: count(SELECTORS.ACTIVITIES_ENTRY),
	lazyLoaderExist     : isVisible(SELECTORS.LAZY_LOADER),
	lazyLoaderRemoved   : isHidden(SELECTORS.LAZY_LOADER),
	scrollList          : triggerable('scroll', SELECTORS.MAIN_CONTAINER),
	activityDate				: collection('.timeline-list-container', {
		date: text('.activity-date')
	}),
	exportActivity			: clickable('#export-activities'),
	clickEmberTransitionLink: () => triggerEvent(
		'[data-ember-transition*="ticket"]',
		'click',
		{
			metaKey: true,
			ctrlKey: true
		}
	)
});