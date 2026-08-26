import Component from '@glimmer/component';
import Table from 'ember-light-table';

import { action } from '@ember/object';
import { tracked, cached } from '@glimmer/tracking';
import { singularize, pluralize } from 'ember-inflector';
import { isBlank } from '@ember/utils';
import {inject as service} from '@ember/service';

// Constants
import {
	ADD_MODAL_PROPERTIES,
	ENTITY_TYPE,
	ENTITY_TYPE_NOT_FOUND_IMG,
	NODE_PROPERTIES
} from 'freshservice/constants/relationship-map';
import { jsonStringify } from 'freshservice/utils/common';

export default class AddRelationships extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service currentAccount;

	@tracked page = 1;
	@tracked nodesData = {};
	@tracked searchTerm = '';
	@tracked listCallInProgress;
	@tracked selectedEntityNode=ADD_MODAL_PROPERTIES.ENTITY_TYPES[0];
	@tracked selectedSubNode=ADD_MODAL_PROPERTIES.DEFAULT_ASSET_NODE_TYPE;
	@tracked nodeTypes;

	// Class properties
	perPage = 20;


	constructor() {
		super(...arguments);
		this.args.nodeTypes.then(nodeTypes => {
			this.nodeTypes = nodeTypes;
			this.fetchNodes();
		});
	}

	fetchNodes() {
		let url = this.constructURL(),
			responseRoot = 'nodes';

		this.listCallInProgress = true;

		return this.fetch.request(url)
			.then((response) => {
				this.nodesData = {
					results: response[responseRoot],
					meta: response.meta
				}

				this.listCallInProgress = false;
			});
	}
	
	constructURL(term) {
		let currentNodeData = this.args.currentNodeData,
			currentNodeModule = pluralize(currentNodeData.type),
			selectedType = this.selectedTypeValue,
			url, params = {page: this.page, per_page: this.perPage};

		if(term) {
			// search url
			if (this.selectedEntityType === ENTITY_TYPE.SOFTWARE) {
				url = ADD_MODAL_PROPERTIES.SOFTWARE_SEARCH_URL;
				params.search_term = term;
				if (!this.selectedSubNode.default) {
					params.filter = jsonStringify([{
						condition: 'status_id',
						operator: 'is_in',
						value: this.selectedSubNode.value
					}]);
				}
			} else if (this.selectedEntityType === ENTITY_TYPE.ASSET) {
				url = ADD_MODAL_PROPERTIES.ASSET_SEARCH_URL;
				params.q = term;
				params.ids_to_exclude = this.args.currentNodeData.id;
			} else {
				url = `${ADD_MODAL_PROPERTIES.NODE_SEARCH_URL}/${this.selectedEntityNode.searchDomain}`;
				params.q = term;
			}

		} else {
			// list url
			params.option = pluralize(selectedType);
			url = `${ADD_MODAL_PROPERTIES.ASSET_LIST_URL}/${currentNodeModule}/${currentNodeData.id}`;
			if (this.selectedEntityType === ENTITY_TYPE.SOFTWARE && !this.selectedSubNode.default) {
				params.status = this.selectedSubNode.value;
			}
		}
		if (this.selectedEntityType === ENTITY_TYPE.ASSET && !this.selectedSubNode.default) {
			params.ci_type_id = this.selectedSubNode.id;
		}
		params = Object.keys(params).map(k => (`${k}=${encodeURIComponent(params[k])}`)).join('&');
		return `${url}?${params}`;
	}

	search(resetPage) {
		let url;

		if(this.isSearchTriggered) {

			if(resetPage) {
				this.page = 1;
			}

			url = this.constructURL(this.searchTerm);

			return this.fetch.request(url).then(response => {
				let nodeList = [];

				if(response.results) {
					response.results.forEach(node => {
						let nodeId = node.display_id ?? node.id;
						nodeId = node.agent_id ?? nodeId;
	
						// Skip current node from the search list
						if(this.args.currentNodeData.id !== nodeId) {
							nodeList.push({
								...node,
								id: nodeId,
								name: node.name ? node.name : node.value
							});
						}
					});
				} else if (response.applications) {
					nodeList = response.applications;
				}

				this.nodesData = {
					results: nodeList,
					meta: response.meta
				}
			});
		} else {
			return this.fetchNodes(); 
		}
	}

	get selectedEntityType() {
		return this.selectedEntityNode ? this.selectedEntityNode.value : null;
	}

	get hasSubEntityType() {
		return this.selectedEntityNode.value === ENTITY_TYPE.SOFTWARE || this.selectedEntityNode.value === ENTITY_TYPE.ASSET;
	}

	get searchPlaceholder() {
		return this.selectedSubNode ? this.selectedSubNode.name : this.selectedEntityNode.name;
	}

	get noRecordsText() {
		return this.intl.t('fs.assets.relationship_map.add_modal.no_data_available', {
			node_type: pluralize(this.selectedEntityNode.name.toLowerCase())
		});
	}

	get noRecordsImg() {
		if ( this.isSearchTriggered ) {
			return ENTITY_TYPE_NOT_FOUND_IMG.ENTITY_SEARCH;
		}
		const entityType = singularize(this.selectedTypeValue);
		return ENTITY_TYPE_NOT_FOUND_IMG[entityType] ? ENTITY_TYPE_NOT_FOUND_IMG[entityType] : '';
	}

	get selectedTypeValue() {
		return this.selectedEntityNode.value ? this.selectedEntityNode.value : NODE_PROPERTIES.NODE_TYPE_ASSET;
	}

	// We are temporarily hiding pagination for non asset types on search
	get hidePagination() {
		return this.isSearchTriggered && this.selectedEntityNode.value;
	}

	get isSearchTriggered() {
		return this.searchTerm.length > ADD_MODAL_PROPERTIES.MIN_SEARCH_LENGTH;
	}

	@cached
	get table() {
		return Table.create({
			columns: this.columns,
			rows: this.nodesData.results
		});
	}

	get meta() {
		let totalPages = this.nodesData.meta
			? Math.ceil(parseInt(this.nodesData.meta.count) / this.perPage)
			: 0;

		return {
			...this.nodesData.meta,
			totalPages
		};
	}

	get nodes() {
		return  Object.keys(this.nodesData).length > 0 ? this.nodesData.results : [];
	}

	get columns() {
		let relTypeColumn = ADD_MODAL_PROPERTIES.COLUMNS[2];

		relTypeColumn.relationshipTypes = this.args.relationshipTypes;

		return ADD_MODAL_PROPERTIES.COLUMNS;
	}

	get nextPageDisabled() {
		return (this.meta.totalPages === 0) || (this.meta.totalPages === this.page);
	}

	get hasSelection() {
		return this.table.selectedRows.length;
	}

	get isSelectAllEnabled() {
		// meta not available for non asset types
		let count = this.selectedEntityNode.value ? this.nodes.length : this.meta.count;

		return count > 0;
	}

	get defaultEntityType() {
		return {
			entityType: this.nodeTypes ? this.nodeTypes.entityTypes[0] : ''
		}
	}

	get defaultSubEntityType() {
		let defaultEntityVal = ADD_MODAL_PROPERTIES.DEFAULT_ASSET_NODE_TYPE;
		if ( !this.nodeTypes ) {
			return {subEntityType: defaultEntityVal};
		}
		if (this.selectedEntityType === ENTITY_TYPE.ASSET) {
			defaultEntityVal = this.nodeTypes.defaultAssetType;
		} else if ( this.selectedEntityType === ENTITY_TYPE.SOFTWARE) {
			defaultEntityVal = this.nodeTypes.defaultSoftwareType;
		}
		return {
			subEntityType: defaultEntityVal
		};
	}

	get entityChoices() {
		if ( !this.nodeTypes ) { return [] }
		switch (this.selectedEntityType) {
			case ENTITY_TYPE.ASSET:
				return this.nodeTypes.assetTypes;
			case ENTITY_TYPE.SOFTWARE:
				return this.nodeTypes.softwareTypes;
		}
		return []
	}

	get entityLabel() {
		return this.intl.t(`fs.common.${this.selectedEntityType}_type`);
	}

	validateForm() {
		let isFormValid = true;

		this.table.selectedRows.forEach(node => {
			let relationshipAssociated = node.get('relationshipType');

			node.set('errors', !relationshipAssociated);

			if(!relationshipAssociated) {
				isFormValid = false;
			}
		});

		return isFormValid;
	}

	@action
	onEntityUpdate(model, property, entity) {
		if ( property === 'entityType') {
			if ( entity.value === ENTITY_TYPE.SOFTWARE || entity.value === ENTITY_TYPE.ASSET ) {
				entity.option = true;
				this.selectedEntityNode = entity;
				this.selectedSubNode = this.defaultSubEntityType.subEntityType;
			} else {
				this.selectedSubNode = null;	
				this.selectedEntityNode = entity;
			}
		} else if (property === 'subEntityType') {
			this.selectedSubNode = entity;
		}
		this.page = 1;
		this.searchTerm = '';
		this.fetchNodes();
	}

	@action
	searchNodes(term) {
		this.searchTerm = isBlank(term) ? '' : term;

		this.search(true);
	}

	@action
	async addRelationship() {
		let currentNodeData = this.args.currentNodeData,
			// This mapping to be removed after a bug fix
			module = currentNodeData.type === 'user' ? 'requesters' : pluralize(currentNodeData.type),
			url = `${module}/${currentNodeData.id}/relationships`,
			response,
			statusJobUrl;

		let options = {
			method: 'POST',
			body: {}
		};

		if(this.validateForm()) {

			options.body.relationships = this.table.selectedRows.map(node => {
				let relationshipType = node.get('relationshipType');
				return {
					relationship_type: {
						id: relationshipType.id,
						stream: relationshipType.stream
					},
					node_type: this.selectedTypeValue == ENTITY_TYPE.SOFTWARE ? 'software' : this.selectedTypeValue,
					// use display_id for asset node types
					node_id: this.selectedEntityType === ENTITY_TYPE.ASSET ? node.get('display_id') : node.get('id')
				}
			});

			this.args.clearMap();
			this.args?.toggleProgressLoader?.(true);
			response = await this.fetch.request(url,options);
			statusJobUrl = `jobs/${response.job_id}`;
			this.args.openStatusPoll.perform(statusJobUrl, this.selectedEntityNode);
		}
	}

	@action
	setPageNav(page) {
		this.page = page;

		this.isSearchTriggered ? this.search() : this.fetchNodes();
	}

	@action
	onNextPageClick() {
		this.setPageNav(this.page + 1);
	}

	@action
	onPrevPageClick() {
		this.setPageNav(this.page - 1);
	}
}
