import Component from '@glimmer/component';
import { set, get, action, setProperties } from '@ember/object';
import { inject as service } from '@ember/service';
import { CUSTOM_WIDGET_GRID_OPTIONS } from 'freshservice/constants/dashboard/grid-options';
import autoImportGridstack from 'freshservice/utils/dynamic-auto-imports/gridstack';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import canFit from 'freshservice/utils/can-fit';
import svgJar from 'freshservice/helpers/svg-jar';
import { task } from 'ember-concurrency';
import { htmlSafe } from '@ember/template';
import { next } from '@ember/runloop';
import { focusOnErrorField } from 'freshservice/utils/form-field-utils/common';

export default class WidgetCustomComponent extends Component {
	@service intl;
	@service store;
	@service router;
	@service currentUser;
	@service currentAccount;
	@service dashboard;
	@service pageNavValidation;
	@service agentsGroups;
	@service flashMessages;
	@service announcer;
	sideWrapperOffset = 130;

	@reads('args.model') model;
	@tracked showFormErrors = false;
	@tracked deleteWidgetData = null;
	@tracked showDialogBox = false;
	@tracked selectedWidget = null;
	@tracked isWidgetInValid = false;
	@tracked isWidgetList = true;
	@tracked cancelDialogBox = false;
	@tracked gridOptions = Object.assign({}, CUSTOM_WIDGET_GRID_OPTIONS, this.options);
	@tracked isGridstackImported = false;
	@tracked deleteWidgetButtonId = '';
  @tracked widgetConfigTriggerElement = null;

	get widgets() {
		return this.args.model.widgets.filterBy('_destroy', false);
	}

	get isDefaultDashboard() {
		return (this.args.model.isShared !== undefined) ? !this.args.model.isShared : false;
	}

	get widgetFeatureAvailability() {
		return ((['leaderboard', 'achievement'].some((widget) => this.widgets.getEach('typeName').includes(widget))
		&& !this.dashboard.gamificationFeature) ||
		(["avg_first_response", "avg_resolution", "sla"].some((widget) => this.widgets.getEach('typeName').includes(widget))
		&& !this.dashboard.freshvisualsFeature));
	}

	get dashboardName() {
		if(this.currentAccount.hasFeature('team_dashboard')) {
			return this.args.model.name;
		}

		return this.intl.t('fs.dashboard.title');
	}

	// Sorting the widgets to match the view order (For proper keyboard navigation)
	get currentDashboardWidgets() {
		return this.dashboard.reorderWidgetsInVisibleOrder(this.widgets);
	}

	constructor() {
		super(...arguments);
		// TODO [CLEANUP_CLASSIC_UI]: The dew_migration_banner banner height calculation is added for the DEW migration banner displayed prior to enforcing DEW globally. This can be removed once DEW is rolled out to all users.
		// START
		const dewMigrationBannerEl = document.querySelector('#dew_migration_banner');
		const dewMigrationBannerHeight = dewMigrationBannerEl?.offsetHeight || 0;
		if (dewMigrationBannerHeight > 0) {
			this.sideWrapperOffset += dewMigrationBannerHeight;
		}
		// END
		this.importGridstack();
		this.pageNavValidation.currentInstance = this.args.model;
	}

	pushToStore(newWidget) {
		let widget = canFit(this.widgets, newWidget);
		this.args.model.widgets.pushObject(widget);
	}

	@action
	importGridstack() {
		if(!this.isGridstackImported) {
			autoImportGridstack('drag-drop').then((modules) => {
				window.gridstackInstance = modules[0];
				this.isGridstackImported = true
			});
		}
	}

	@action
	addWidget(widgetData) {
		let widget = {
      name: widgetData.title || '',
      type: widgetData.type,
      width: widgetData.dimension.width,
      height: widgetData.dimension.height,
			moduleType: widgetData.moduleType,
      x: 0,
      y: 0,
			configData: widgetData.configData
    };
		let newWidget = this.store.createRecord('widget', widget);
		let configData = this.store.createFragment(`fragments/widget-config/${widgetData.name}`, widget.configData);
    set(newWidget, 'configData', configData);
		this.selectedWidget = newWidget;
		this.isWidgetList = false;
		this.pushToStore(newWidget);
	}

	@action
	onWidgetPositionChange(ev, items) {
    // TODO: Need to optimise this array functionality.
    // Change this metge on save the dashboard widgets.
    // Send gridstack item to parent component.
	let item = null;
	for (item of items) {
		let widget = this.widgets.findBy('_uniq', item.id);
		setProperties(widget, {
			'x': item.x,
			'y': item.y
		});
		}
	}

	@action
	deleteWidget(widget) {
		this.widgets.removeObject(widget);
		setProperties(widget, {
			'_destroy': true,
			'widgetType': widget.type
		});

		if (get(widget, 'isNew')) {
      widget.deleteRecord();
    }

		this.showDialogBox = false;
		this.deleteWidgetData = null;
		this.isWidgetList = true;
		this.selectedWidget = null;
	}

	@action
	widgetConfig(widget, event) {
		if (this.selectedWidget) {
			this.selectedWidget.validate().then(({ validations }) => {
				if (get(validations, 'isValid')) {
					this.selectedWidget = widget;
					this.isWidgetList = false;
				} else {
					this.backWidgets.perform();
				}
			});
		} else {
			this.selectedWidget = widget;
			this.isWidgetList = false;
		}

		this.clickWidget(widget, "edit", event);
	}

	@(task(function* () {
		let { validations } = yield this.selectedWidget.validate();

		if (validations.isValid) {
			this.showFormErrors = false;
			this.isWidgetList = true;
			this.selectedWidget = null;
			this.isWidgetInValid = false;
			// Focus back to the element which triggered widget config
			next(() => {
				this.widgetConfigTriggerElement && this.widgetConfigTriggerElement.focus();
				this.announcer.a(this.intl.t("fs.dashboard.edit.aria_live_content.widget_edit_successful"));
			});
		} else {
			this.showFormErrors = true;
			this.isWidgetInValid = validations.isInvalid;
			next(() => {
				focusOnErrorField(document.querySelector('.widgets-sidebar'));
				this.announcer.immediate(this.intl.t("fs.dashboard.edit.aria_live_content.widget_edit_failed"));
			});
		}
	}).drop()) backWidgets;

	@action
	showDeleteConfirmation(value, event) {
		this.deleteWidgetData = value;
		this.showDialogBox = true;
		this.deleteWidgetButtonId = `#${event.target.id || event.currentTarget.id}`;
	}

	get isModelDirty() {
		let currModel = this.args.model;
		let widgetDirtyArray = [];
		let isSelectedWidgetDirty = false;

		currModel.widgets.forEach((item) => {
			widgetDirtyArray.push(item.hasDirtyAttributes);
		});

		let isModelDirty = currModel.hasDirtyAttributes;
		let isWidgetsDirty = widgetDirtyArray.includes(true);

		if (this.selectedWidget) {
			isSelectedWidgetDirty = this.selectedWidget.configData.hasDirtyAttributes;
		}

		return isModelDirty || isWidgetsDirty || isSelectedWidgetDirty;
	}

	@action
	showCancelDialogBox() {
		if (this.isModelDirty) {
			this.cancelDialogBox = true;
		} else {
			this.cancelTransitionToPage();
		}
	}

	@action
	cancelButton() {
		this.args.model.rollbackAttributes();
		this.args.model.widgets.toArray().forEach(item => {
			item?.configData.rollbackAttributes();
			item?.rollbackAttributes()
		});
		this.cancelTransitionToPage();
	}

	@action
	cancelTransitionToPage() {
		if(this.isDefaultDashboard)
			return this.router.transitionTo('dashboard');

		let transitionToPage = (this.args.model.id) ? `/dashboard/${this.args.model.id}` : 'dashboard';
		return this.router.transitionTo(transitionToPage);
	}

	@action
	saveRecord(model) {

		if(!model.validations.isValid) {
			this.showFormErrors = true;
			return;
		}

		if (this.widgetFeatureAvailability) {
			this.flashMessages.danger(this.intl.t('fs.dashboard.edit.feature_not_available'));
			return;
		}

		let msgKey = model.isNew ? 'create' : 'update';
		return model.save().then((data) => {

			model.widgets.toArray().forEach(item => item.rollbackAttributes());
			this.isWidgetList = true;

			this.flashMessages.success(this.intl.t(`fs.dashboard.success.${msgKey}`, {dashboard_name: this.model.name}));
			if(this.isDefaultDashboard) {
				this.router.transitionTo('dashboard.index');
			}
			else {
				this.router.transitionTo('dashboard.show', data.id);
			}
		}).catch((e) => {

			let error = e.errors[0];
			let errorCases = ["gamification_feature_require", "freshvisuals_feature_require", "round_robin_feature_require", "round_robin_group_require", "agent_availability_user_access"];

			if(error.detail.field === "max_dashboard_reached") {
				this.flashMessages.danger(this.intl.t('fs.dashboard.errors.max_dashboard_reached'));
			}

			else if(error.detail.field === "changes_detected") {
				let outOfSyncToaster = htmlSafe(this.intl.t('fs.dashboard.edit.dashboard_out_of_sync_link', {
					refreshLink: window.location.href,
					refreshContent: svgJar.compute(['refresh-combined'])
				}));
				this.flashMessages.danger(outOfSyncToaster);
			}

			else if (errorCases.includes(error.detail.field)) {
				this.flashMessages.danger(this.intl.t('fs.dashboard.edit.feature_not_available'));
			}

			else if (error.status == "403") {
				const messageKey =
					error.detail?.code === "access_denied"
						? "fs.errors.access_denied"
						: "fs.dashboard.errors.feature_unavailable";
				this.flashMessages.danger(this.intl.t(messageKey));
			}

			else {
				this.flashMessages.danger(this.intl.t(`fs.dashboard.errors.${msgKey}`));
			}
		});
	}

	@action
	updateRecord(model) {
		if (!this.isWidgetList) {
			this.selectedWidget.validate().then(({ validations }) => {
				if (get(validations, 'isValid')) {
					this.saveRecord(model);
				} else {
					this.backWidgets.perform();
				}
			});
		} else {
			this.saveRecord(model);
		}
	}

	@action
	didInsert(element) {
		if(window.keyboardUser) {
			element.focus();
		}
	}

	@action
	clickWidget(widget, clickAction, event) {
		this.widgetConfigTriggerElement = event.target;
		next(() => {
			let widgetFirstElement = document.querySelector('.back_to_widgets');
			widgetFirstElement && widgetFirstElement.focus();
		});
		if(clickAction === "add") {
			this.addWidget(widget);
		}
	}
  
	willDestroy() {
		super.willDestroy(...arguments);
		window.gridstackInstance = null;
		this.selectedWidget = null;
		this.pageNavValidation.currentInstance = null;
		this.args.model.rollbackAttributes();
		this.args.model.widgets.toArray().forEach(item => {
			item?.configData.rollbackAttributes();
			item?.rollbackAttributes()
		});
	}
}
