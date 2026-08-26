import { create, text, collection, hasClass, clickable, isPresent } from 'ember-cli-page-object';

const footer = '.overview-list-display-footer-button';
const heading = '.overview-list-display-heading';
const carousel_button = '.carousel-button';
const syncOverviewLabel = '.sync-overview-label';
const syncOverviewLeftOver = '.sync-overview-leftover';
const integrationImageAnchors = '.sync-overview-summary-images a';
const discoveredValue = '.discovery-status-value';
const discoveryStatus = '.discovery-status';
const savingsBody = '.savings-body';
const savingsDelta = '.savings-delta';
const percentChange = '.savings-change-percent';
const syncOverviewCard = '.sync-overview';
const discoveryStatusCard = '.discovery-status-tab';
const savingsCard = '.savings-tab';
const overviewCard = '.overview-list-display';

export default create({
	cards: collection(overviewCard, {
		heading: text(heading),
		footerText: text(footer),
		footerClick: clickable(footer),
		carouselCollection:  collection(`${carousel_button}`, {
			hasSelected: hasClass('selected')
		}),
	}),
	syncOverview: {
		isPresent: isPresent(syncOverviewCard),
		label: text(syncOverviewLabel),
		leftOver: text(syncOverviewLeftOver),
		images: collection(integrationImageAnchors),
	},
	discoveryStatus: {
		isPresent: isPresent(discoveryStatusCard),
		status: collection(discoveryStatus, {
			value: text(discoveredValue)
		})
	},
	savings: {
		isPresent: isPresent(savingsCard),
		body: collection(savingsBody, {
			delta: text(savingsDelta),
			change: {
				text: text(percentChange)
			}
		})
	}
});
