
// We have excluded this file in production build. Need to revisite this codebase

import Component from '@ember/component';
import fetch from 'fetch';
import {get, set, computed} from '@ember/object';
import { A } from '@ember/array';

export default Component.extend({
	tagName: '',
	selected: '',
	options: A([]),
	canAssume: computed(function () {
		return false;
		// return get(this, 'currentUser.userData.assumableAgents').length ? true : false;
	}),
	assumedIdentity: computed(function(){
		return get(this, 'currentUser.isAssumedUser');
	}),
	didInsertElement() {
		this._super(...arguments);
		if (get(this, 'canAssume')) {
			this.send('fetchAgents', get(this, 'currentUser.userData.id'));
		}
	},
	actions: {
		assumeIdentity(selected) {
			set(this, 'selected', selected);
			let token = get(this, 'currentAccount').getCsrfToken();
			fetch(`/api/_/agents/${selected.id}/assume_identity`, {
				method: 'PUT',
				credentials: 'include',
				headers: {
					'X-CSRF-Token': token,
					'Content-Type': 'application/json; charset=utf-8'
				}
			}).then(res => res.json()).then(res => {
				if (res.data.assume) {
					window.location.reload();
				}
			});
		},
		async fetchAgents(id) {
			let agents = await fetch(`/api/_/agents/${id}/assumable_agents`, {
				method: 'GET',
				credentials: 'include'
			}).then(res => res.json()).then(res => {
				return res.data;
			});
			set(this, 'options', agents);
		}
	}
});
