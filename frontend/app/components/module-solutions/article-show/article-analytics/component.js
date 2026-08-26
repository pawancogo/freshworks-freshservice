import Component from '@ember/component';

import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { get, set, setProperties, computed } from '@ember/object';

export default Component.extend({
	currentUser: service(),
	solutions: service(),
	resetAnalytics: task(function* () {

		yield get(this, 'model').resetAnalytics().then(() => {

			setProperties(get(this, 'model'), { thumbsUp: 0, thumbsDown: 0 });

			get(this, 'flashMessages').success(get(this, 'intl').t('fs.solutions.article.analytics_reset_success'));
			set(this, 'resetAnalyticsModal', false);

		});

	}).drop(),

	hasDeletePrivilege: computed('model', function(){
		return this.currentUser.hasScopedAbilities(['delete_solution'], get(this,'model'));
	})

});
