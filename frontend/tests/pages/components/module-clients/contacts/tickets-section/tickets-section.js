import { find } from '@ember/test-helpers';
import {
	create,
	isPresent,
	collection,
	isVisible,
	triggerable,
} from 'ember-cli-page-object';

const container = '.tickets-section-container';
const infinityLoader = '[data-test-infinity-loader]';
const cardItem = '.tcpr-list-card-item';

export default create({
	ticketsListContainerPresent: isPresent(container),
	isInfinityLoaderVisible: isVisible(infinityLoader),
	list: collection(cardItem, {}),
	scrollInfinityLoaderInView: async () => {
		const loader = await find(infinityLoader);
		await loader?.scrollIntoView();
		return loader;
	},
	scrollList: triggerable('scroll', container),
});
