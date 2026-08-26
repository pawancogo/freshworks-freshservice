import {
	create,
	isVisible,
	clickable,
	collection,
	fillable,
	text,
	attribute,
	value,
	property,
	hasClass,
} from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { WIDGET_TYPES } from 'freshservice/constants/dashboard/widget-library';

export default create({
	pageHeading: text('[data-test-id="dashboard-page-heading"]'),
	isDashboardEmpty: isVisible('[data-test-id=dashboard-empty-wrapper]'),
	isSaveBtnVisible: isVisible('[data-test-id=dashboard-btn-save]'),
	clickSaveBtn: clickable('[data-test-id=dashboard-btn-save]'),
	isCancelBtnVisible: isVisible('[data-test-id=dashboard-btn-cancel]'),
	clickCancelBtn: clickable('[data-test-id=dashboard-btn-cancel]'),
	isDashboardNameFieldVisible: isVisible('[data-test-field-name=name]'),
	fillDashboardName: fillable('[data-test-field-name=name] input'),
	isVisibilityRadioGroupVisible: isVisible('.radio-field[data-test-field-name=visibility]', { multiple: true }),
	visibilityRadioButtonLabels: collection('.radio-field[data-test-field-name=visibility] label'),
	isWorkspaceFieldVisible: isVisible('[data-test-field-name="configData.workspaceId"]'),
	addWidgetButtonsTitle: text('[data-test-id=widget-list-title]'),
	addWidgetButtons: collection('[data-test-id^=add-widget-btn-]', {
		dataTestId: attribute('data-test-id', this),
		isDisabled: property('disabled', this),
	}),
	clickWidgetFormBackBtn: clickable('[data-test-id=widget-form-back-btn]'),
	widgetForm: {
		title: text('[data-test-id=widget-form-title]'),
		subTitle: text('[data-test-id=widget-form-subtitle]'),
		isModuleTypeFieldVisible: isVisible('[data-test-field-name=moduleType]'),
		isFilterIdFieldVisible: isVisible('[data-test-field-name="configData.filterId"]'),
		multiWorkspaceFilterOptions: collection('[data-test-field-name="configData.filterId"] .ember-power-select-group', {
			groupName: text('.ember-power-select-group-name .ws-name'),
			filterName: text('.ember-power-select-option', { multiple: true }),
		}),
		getMultiWorkspaceFilterOptions: getter(async function () {
			await clickTrigger('[data-test-field-name="configData.filterId"]');
			return this.multiWorkspaceFilterOptions.map(({ groupName, filterName }) => ({ groupName, filterName }));
		}),
		isSubFilterIdFieldVisible: isVisible('[data-test-field-name="configData.subFilterId"]'),
		isWidgetGroupFieldVisible: isVisible('[data-test-field-name="configData.group"]'),
		isWidgetCategoryFieldVisible: isVisible('[data-test-field-name="configData.category"]'),
		isWidgetLabelFieldVisible: isVisible('[data-test-field-name="configData.label"]'),
		widgetLabelFieldValue: value('[data-test-field-name="configData.label"] input'),
		fillWidgetLabel: fillable('[data-test-field-name="configData.label"] input'),
		isLabelErrorVisible: isVisible('[data-test-field-name="configData.label"] .form-field--errors'),
		isThresholdWarningFieldVisible: isVisible('[data-test-field-name="configData.thresholdAlert"]'),
		fillThresholdWarningField: fillable('[data-test-field-name="configData.thresholdAlert"] input'),
		isThresholdCriticalFieldVisible: isVisible('[data-test-field-name="configData.thresholdMin"]'),
		fillThresholdCriticalField: fillable('[data-test-field-name="configData.thresholdMin"] input'),
		palletFields: collection('[data-test-id^=wl-palette-field-]', {
			dataTestId: attribute('data-test-id', this),
			selectColor: clickable('label'),
		}),
		clickCategoryDropdown: clickable('[data-test-field-name="configData.category"] .ember-power-select-trigger'),
		categoryDropdownOptions: collection('[data-test-field-name="configData.category"] .ember-power-select-option', {
			categoryName: text('.ember-power-select-option'),
		}),
	},
	widgetList: collection('[data-test-id^=widget-layout-]', {
		dataTestId: attribute('data-test-id', this),
		title: text('.widget--title-content'),
		classNames: attribute('class', this),
		isDeleteIconVisible: isVisible('.delete-icon-container button', { resetScope: true, multiple: true }),
		clickDeleteIcon: clickable('.delete-icon-container button', { resetScope: true }),
		isMoreDropdownVisible: isVisible('.ember-basic-dropdown'),
		typeSpecificElements: getter(function () {
			const type = parseInt(this.dataTestId.split("widget-layout-")[1].split("-")[0]);
			return getWidgetSpecificElements(type, `[data-test-id="${this.dataTestId}"]`);
		}),
	}),
	confirmationModal: {
		scope: '.ember-modal-confirm',
		title: text('#modal-title'),
		body: text('[data-test-id=ui-modal-body]'),
		clickProceedBtn: clickable('[data-test-id=modal-submit]'),
	},
	agentAvailabilityModal: {
		scope: '.agent-availability-modal',
		title: text('#modal-title'),
		subTitle: text('[data-test-id=waa-modal-subtitle]'),
		agents: collection('[data-test-id^=waa-agent-item-]', {
			name: text('[data-test-id^=waa-item-name-]'),
			toggleSwitch: clickable('[data-test-id^=waa-item-toggle-] label'),
			agentPreference: 'availability-mode'
		}),
	},
	agentAvailabilityListModal: {
		scope: '.agent-availability-list-modal',
		title: text('#modal-title'),
		subTitle: text('[data-test-id=waa-modal-subtitle]'),
		agents: collection('[data-test-id^=waa-agent-item-]', {
			name: text('[data-test-id^=waa-item-name-]'),
			toggleSwitch: clickable('[data-test-id^=waa-item-toggle-] label'),
			agentPreference: 'availability-mode'
		}),
	},
	freshvisualsModal: {
		scope: '.freshvisuals-modal',
		title: text('#modal-title'),
		isIframeVisible: isVisible('iframe'),
	},
	chartTableViewModal: {
		scope: '.chart-table-view-modal',
		title: text('#modal-title'),
		isTableOnly: hasClass('table-only', this),
		tableData: collection('.highcharts-data-table tbody tr', {
			label: text('th'),
			count: text('td'),
		}),
		closeModal: clickable('[data-test-id=ember-modal-close]'),
	},
	sampleDashboard: {
		isTitleVisible: isVisible('[data-test-id=sample-dashboard-title]'),
		previewImgSrc: attribute('src', '[data-test-id=dashboard-preview-img]'),
		clickHowItWorksBtn: clickable('#preview_dashboard_video'),
		clickDismissSampleDashboard: clickable('#dismiss_sample_db_banner'),
		isVideoDemoModalVisible: isVisible('.demo-video-container'),
		videoSrc: attribute('src', '.demo-video-container iframe'),
	},
});

function getWidgetSpecificElements(type, scope) {
	switch (true) {
		case [WIDGET_TYPES.scoreCard, WIDGET_TYPES.approval].includes(type):
			return create({
				scope,
				scorecardCount: text('.scorecard-count'),
				cardLink: attribute('href', 'a'),
			})
		case [WIDGET_TYPES.avgFirstResponse, WIDGET_TYPES.avgResolution, WIDGET_TYPES.sla].includes(type):
			return create({
				scope,
				iframeUrl: attribute('src', 'iframe'),
				timerText: text('.timer_text'),

			})
		case WIDGET_TYPES.leaderBoard === type:
			return create({
				scope,
				subLabel: text('[data-test-id=wl-sublabel]'),
				isMoreInfoLinkVisible: isVisible('[data-test-id=wl-more-info-link]'),
				userCards: collection('[data-test-id^=wl-card-]', {
					isCurrent: hasClass('current', this),
					username: text('[data-test-id^=wl-username-]'),
					trophy: text('[data-test-id^=wl-trophy-]'),
				}),
				currentUser: getter(function () {
					return this.userCards.findOneBy('isCurrent', true);
				}),
				isCarouselNavigationVisible: isVisible('[data-test-id=wl-carousel-navigation]'),
				clickPrev: clickable('[data-test-id=wl-carousel-navigation] button', { at: 0 }),
				clickNext: clickable('[data-test-id=wl-carousel-navigation] button', { at: 1 }),
			})
		case [WIDGET_TYPES.donutChart, WIDGET_TYPES.barChart].includes(type):
			return create({
				scope,
				clickTitle: clickable('.widget-donut-title'),
				clickViewAll: clickable('[data-test-id^=wp-view-all-]'),
				/**
				 * Returns an array of chart items with name, count, and link properties.
				 * Accesses the Highcharts chart instance via the global Highcharts.charts array
				 * using the chart ID from the data-highcharts-chart attribute.
				 */
				chartItems: getter(function () {
					const chartContainer = document.querySelector(`${scope} .chart-container`);
					if (!chartContainer) return [];

					try {
						const chartId = chartContainer.getAttribute('data-highcharts-chart');
						// eslint-disable-next-line no-undef
						if (chartId && typeof Highcharts !== 'undefined' && Highcharts.charts) {
							// eslint-disable-next-line no-undef
							const chart = Highcharts.charts[parseInt(chartId)];
							if (chart && chart.series && chart.series[0] && chart.series[0].data) {
								const seriesData = chart.series[0].data;
								return seriesData
									.filter(point => point && point.name && (point.y !== undefined || point.label !== undefined))
									.map(point => ({
										label: point.name || '',
										count: point.y !== undefined ? point.y : (point.label || 0),
										link: point.link || null
									}));
							}
						}
					} catch (e) {
						// If Highcharts is not available or chart not loaded, fall back to empty array
					}

					return [];
				})
			})
		case WIDGET_TYPES.agentAvailability === type:
			return create({
				scope,
				subLabel: text('.sub-text'),
				availabilityCount: text('.availability-count', { multiple: true }),
				clickMoreInfo: clickable('[data-test-id=waa-more-info-btn]'),
			});
		case WIDGET_TYPES.achievements === type:
			return create({
				scope,
				nextLevelInfo: text('[data-test-id=wa-next-level-info]'),
				badgeNames: text('.achievement-badge-name', { multiple: true }),
			});
		default:
			return {};
	}
}
