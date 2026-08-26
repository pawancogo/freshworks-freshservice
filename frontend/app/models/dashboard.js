import Model from '@ember-data/model';
import attr from 'ember-data/attr';
import { memberAction } from 'ember-api-actions';
import { hasMany, belongsTo } from 'ember-data/relationships';
import { validator, buildValidations } from 'ember-cp-validations';
import { computed } from '@ember/object';
import { VISIBILITY_VALUE } from 'freshservice/constants/dashboard/fields';

const Validations = buildValidations({
	name: {
		validators: [
			validator('presence', true),
			validator('length', {
				max: 100
			})
		]
	},
	visibility: validator('presence', {
		presence: computed('model.isShared', function(){
			return this.model.isShared !== false;
		})
	}),
	group_id: validator('presence', {
		presence: true,
		disabled: computed('model.visibility', function() {
			return this.model.visibility !== VISIBILITY_VALUE.GROUP;
		})
	}),
	workspace_id: validator('presence', {
		presence: true,
		disabled: computed('model.visibility', function() {
			return this.model.visibility !== VISIBILITY_VALUE.WORKSPACE;
		})
	})
});

export default class DashboardModel extends Model.extend(Validations) {
	@attr('string') name;
	@attr('boolean', { readOnly: true }) isShared;
	@attr('number') type;
	@attr('number') userId;
	@attr('number') updatedById;
	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
	@belongsTo('user', { readOnly: true }) updatedBy;
	@hasMany('widget', {async: false}) widgets;

	@attr('number') lastModifiedSince;
	@attr('string') visibility;
	@attr('string') group_id;				// No Group Link is used inside the module.
	@attr('string') workspace_id;

	getWidgetData = memberAction({
		path: 'widgets_data',
		type: 'GET',
		urlType: 'findRecord'
	});

	clone = memberAction({
		path: 'clone',
		type: 'POST'
	});

	getAvailableAgents = memberAction({
		path: 'fetch_filter_data',
		type: 'GET'
	});
}
