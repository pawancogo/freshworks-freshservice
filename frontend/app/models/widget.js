import Model, { attr, belongsTo } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import { fragment } from 'ember-data-model-fragments/attributes';
import { computed } from '@ember/object';
import { WIDGET_LIBRARY, getWidgetType } from 'freshservice/constants/dashboard/widget-library';
import { readOnly, not } from '@ember/object/computed';
import { inject as service } from '@ember/service';

const Validations = buildValidations({
	'configData.label': validator('presence', {
		presence: true,
		ignoreBlank: true,
		messageKey: 'fs.dashboard.errors.widget_label'
	}),
	'configData.thresholdAlert': validator('number', {
		allowBlank: true,
		allowString: true,
		lt: readOnly('model.configData.thresholdMin'),
		disabled: not('model.configData.thresholdMin'),
		messageKey: 'fs.dashboard.errors.widget_scorecard_thresholdAlert'
	}),
	'configData.thresholdMin': validator('number', {
		allowBlank: true,
		allowString: true,
		gt: readOnly('model.configData.thresholdAlert'),
		disabled: not('model.configData.thresholdAlert'),
		messageKey: 'fs.dashboard.errors.widget_scorecard_thresholdMin'
	})
});

export default class WidgetModel extends Model.extend(Validations) {
	@service intl;

	@attr('string') name;
	@attr('string') title;
	@attr() type;
	@attr('number') width;
	@attr('number') height;
	@attr('number') x;
	@attr('number') y;
	@attr('number') moduleType;
	@attr('boolean', { defaultValue: true }) active;
	@attr('boolean', { defaultValue: false }) _destroy;
	@fragment('fragments/widget-config/config', { polymorphic: true, typeKey: '$type' }) configData;
	@belongsTo('dashboard', {async: false}) dashboard;

	@attr({}) widgetData;
	@attr() widgetType;

	// This will use while newly creating the widget to compare the widget.
	@computed('id')
	get _uniq() {
		return this.id || Math.random().toString(18).substring(9);
	}

	@computed('type')
	get typeName() {
		let widget = getWidgetType(this.type);
		return widget.name;
	}

	@computed('type')
	get widgetTitle() {
		let widget = getWidgetType(this.type);
		return this.intl.t(widget.title);
	}

	@computed('type')
	get widgetCategory() {
		let widget = WIDGET_LIBRARY.filter( widget => widget.type == this.type)[0];
		return widget.widgetCategory;
	}

}
