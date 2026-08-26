import Component from '@ember/component';
import { get, computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { PIE_BASE_CONFIG, PIE_DISABLED_CONFIG } from 'freshservice/constants/chart-constants';

// constants
const UNLIMITED = 'unlimited';
const SAAS = 'saas';

// TODO [CLEANUP_CLASSIC_UI]: Remove the below constant once classic ui is sunset
const CLASSIC_GRADIENT_COLOURS = [{
	linearGradient: {},
	// blue gradient
	stops: [
		[0, "#18559F"],
		[1, "#1F70FF"]
	]
}, {
	linearGradient: {},
	// green gradient
	stops: [
		[0, "#58D292"],
		[1, "#15BA97"]
	]
}];

const GRADIENT_COLOURS = [{
	linearGradient: {},
	// blue gradient
	stops: [
		[0, 'var(--color-chart-category-01)'],
		[1, 'var(--color-chart-category-01)']
	]
}, {
	linearGradient: {},
	// green gradient
	stops: [
		[0, 'var(--color-chart-category-06)'],
		[1, 'var(--color-chart-category-06)']
	]
}];

export default Component.extend({
	classNames: ['allocation-overview-container summary-sections'],

	currentAccount: service(),

	noContractFeature: computed(function() {
		return !this.currentAccount.hasFeature('contract');
	}),

	allocatedLicenses: computed('model', 'data', function() {
		return get(this, 'model.applicationType') === SAAS
			? get(this, 'data.user_count')
			: get(this, 'data.installation_count');
	}),

	availableLicenses: computed('allocatedLicenses', function() {
		let availableLicenses = (this.purchasedLicenses - this.allocatedLicenses) > 0
			? this.purchasedLicenses - this.allocatedLicenses
			: 0;

		return (this.purchasedLicenses === UNLIMITED)
			? this.purchasedLicenses
			: availableLicenses;
	}),

	purchasedLicenses: computed('data.licenses_purchased', function() {
		return get(this, 'data.licenses_purchased') || 0;
	}),

	chartAvailableCount: computed('allocatedLicenses', 'availableLicenses', function() {
		return (this.availableLicenses === UNLIMITED)
		? (this.allocatedLicenses + 10) * 10
		: this.availableLicenses;

	}),

	isModernPage: computed(function() {
		return window.mode === 'modern-ui';
	}),

	purchasedLicensesToolTip: computed('purchasedLicenses', function() {
		return (this.purchasedLicenses === UNLIMITED)
		? this.get('intl').t('fs.applications.detail.visuals.unlimited')
		: this.purchasedLicenses;

	}),

	allocationData: computed('purchasedLicenses', function () {
			let data = undefined;
			
			if (this.purchasedLicenses) {
				data = [{
					y: this.allocatedLicenses,
					dataLabelValue: this.allocatedLicenses,

					toolTipValue: (this.purchasedLicenses === UNLIMITED) 
						? this.allocatedLicenses 
						: `${ this.calculatePercentage(this.allocatedLicenses, this.purchasedLicenses) }%`,

					
					name: get(this, 'model.applicationType') === SAAS
						? this.get('intl').t('fs.applications.detail.visuals.users')
						: this.get('intl').t('fs.applications.detail.visuals.installs')
				},
				{
					name: this.get('intl').t('fs.applications.detail.license.avilable'),
					y: this.chartAvailableCount,

					dataLabelValue: (this.purchasedLicenses === UNLIMITED) 
						? this.get('intl').t('fs.applications.detail.visuals.unlimited')
						: this.availableLicenses,

					toolTipValue: (this.purchasedLicenses === UNLIMITED) 
						? this.get('intl').t('fs.applications.detail.visuals.unlimited')
						: `${ this.calculatePercentage(this.availableLicenses, this.purchasedLicenses) }%`
				}]
			}

			return [{
				data: data
			}];
	}),

	// eslint-disable-next-line ember/require-computed-property-dependencies
	chartConfig: computed('purchasedLicenses', 'isModernPage', function () {
		let chartConfig = this.purchasedLicenses 
			? deepCloneNestedObject(PIE_BASE_CONFIG)
			: deepCloneNestedObject(PIE_DISABLED_CONFIG);

		chartConfig.subtitle.text = this.get('intl').t('fs.applications.detail.visuals.purchased');
		chartConfig.chart.height = 270;
		chartConfig.chart.width = 400;
		chartConfig.chart.spacingBottom = 30;

		chartConfig.tooltip.formatter = function () {
            return `<span> ${this.point.name} </span></br> ${this.point.toolTipValue}`;
		}	

		chartConfig.plotOptions.pie.dataLabels.format = '{point.name}<br>({point.dataLabelValue})'

		if (this.purchasedLicenses) {
			chartConfig.title.text = this.purchasedLicensesToolTip;
			chartConfig.plotOptions.pie.colors = this.isModernPage ? GRADIENT_COLOURS : CLASSIC_GRADIENT_COLOURS;
		}

		return chartConfig;
	}),

	calculatePercentage: (value, total) => Math.round( (value / total) * 100 )
});
