import Component from '@glimmer/component';
import { action } from '@ember/object';

import {
	API_MAPPING
} from 'freshservice/constants/relationship-map';

export default class RelationshipTypeComponent extends Component {

	get groupedRelationshipTypes() {
		return this.relationshipTypes.then(relationshipTypes => {
			return this.groupRelationships(relationshipTypes);
		});
	}

	get relationshipTypes() {
		return this.args.isBulk ?  this.args.relationshipTypes : this.args.column.relationshipTypes;
	}

	constructRelationshipOptions(relationshipType, isDownstream) {
		return {
			id: relationshipType.id,
			stream: isDownstream ? API_MAPPING.DOWNSTREAM_LINK_TYPE : API_MAPPING.UPSTREAM_LINK_TYPE,
			name: isDownstream ? relationshipType.downstream_relation : relationshipType.upstream_relation
		}
	}

	groupRelationships(relationshipTypes) {

		let groupedRelationshipTypes = [
			{ groupName: 'downstream', options: [] },
			{ groupName: 'upstream', options: [] }
		]

		relationshipTypes.forEach(relationshipType => {
			groupedRelationshipTypes[0].options.push(this.constructRelationshipOptions(relationshipType, true));
			groupedRelationshipTypes[1].options.push(this.constructRelationshipOptions(relationshipType, false));
		});

		return groupedRelationshipTypes;
	}

	filterRelationships(relationshipType, term) {
		let ListToSearch = [];
		
		this.createSearchList([
			...relationshipType.downstream_relation.split(' ')
		], ListToSearch);

		this.createSearchList([
			...relationshipType.upstream_relation.split(' ')
		], ListToSearch);

		return ListToSearch.some(searchableValue => {
			return searchableValue.toLowerCase().startsWith(term.toLowerCase());
		})
	}

	createSearchList(typeSubstrings, searchList) {
		let searchTerm;

		for(let i=0; i< typeSubstrings.length; ++i) {
			searchTerm = '';

			for(let j=i; j< typeSubstrings.length; ++j) {
				searchTerm += searchTerm
					? ` ${typeSubstrings[j]}`
					: typeSubstrings[j];
				
				searchList.push(searchTerm);
			}
		}
	}

	@action
	async search(term) {
		let relationshipTypes = await this.relationshipTypes;

		let filteredRelationships = relationshipTypes.filter(relationshipType => {
			return this.filterRelationships(relationshipType, term);
		})

		return this.groupRelationships(filteredRelationships);

	}

	@action
	onTypeChange(relationshipType) {
		if(this.args.isBulk) {
			this.args.selectedRows.forEach(row => {
				row.setProperties({
					'relationshipType': relationshipType,
					'errors': false
				})
			})

		} else {
			this.args.row.setProperties({
				'relationshipType': relationshipType,
				'selected': relationshipType ? true : false,
				'errors': false
			})
		}
	}

}
