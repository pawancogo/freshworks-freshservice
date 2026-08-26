import Model, { attr, hasMany } from '@ember-data/model';
import { A } from '@ember/array';

export default class MsteamsGroupParentModel extends Model {
	@attr name;
	@hasMany('msteamsGroups', { 
		inverse: 'msteamsGroupParent', 
		defaultValue: A([]) 
	}) msteamsGroups;

	get title(){
		let title=`<span class='ellipsis' title="${this.name}">${this.name}</span>`;
		const whitelistedGroups = this.msteamsGroups.filterBy('isWhitelisted');

		if(whitelistedGroups?.length){
			title+=`<span class="count">(${whitelistedGroups.length})</span>`;
		}

		return title;
	}
}
