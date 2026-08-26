import { collection } from 'ember-cli-page-object';

export default {
	scope: '.post-incident-report-incidents',
	tickets: collection('.content-row-item-card'),
};
