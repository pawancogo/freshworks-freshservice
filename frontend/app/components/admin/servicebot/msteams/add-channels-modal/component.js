import Component from '@glimmer/component';
import { A } from '@ember/array';
import { next } from '@ember/runloop';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import {CHANNELS_SELECTION_LIMIT, CHANNELS_COLUMNS_LIST} from 'freshservice/constants/admin/servicebot/msteams';

class Column {
	@tracked showError = false;
	@tracked rows = A([]);
	loadingTask;

	constructor(column){
		for(let key in column){
			if(Object.hasOwn(column, key)){
				this[key] = column[key];
			}
		}
	}

	get isLoading(){
		return this.loadingTask?.isRunning;
	}
}

export default class MsteamsAddChannelsModalComponent extends Component {
	@service fetch;
	@service intl;
	@service store;
	@service flashMessages;
	@service currentAccount;

	/**
	 * oldWhitelistedGroupIds - Contains initial whitelisted groups i.e initially what we recieve from the api
	 * As we use different API to update channels, model will not get saved and it will still show saved groups has dirty attributes. Hence we need this to check if there are unsaved changes.
	 * Using Set to prevent duplicate entries on updating
	 */
	@tracked oldWhitelistedGroupIds = new Set(this.whitelistedGroupIds);
	@tracked groupParentsArr = A([]);
	@tracked hasErrorFetchingTeams;
	@tracked showSelectionLimitError;
	
	virtualAgent = this.intl.t(`fs.servicebot.${this.currentAccount.hasTempFeature('mee_legacy_va_migrate') ? 'freddy_ai_agent' :'virtual_agent'}`);
	columnsList = [];
	channelSelectionLimit = CHANNELS_SELECTION_LIMIT;

	get whitelistedGroups(){
		return this.msteamsGroups.filterBy('isWhitelisted');
	}

	get whitelistedGroupIds(){
		return this.whitelistedGroups.map(group=>group.id);
	}

	get msteamsGroups(){
		return this.store.peekAll('msteams-group');
	}

	get isGroupsLimitExceeded(){
		return this.whitelistedGroups.length > this.channelSelectionLimit;
	}

	get selectedCountClass(){
		return this.isGroupsLimitExceeded ? 'max-count-error' : '';
	}

	get channelsColumn(){
		return this.columnsList.find(column=>column.name==='channels')
	}

	get isSubmitDisabled(){
		const isUnchanged=this.oldWhitelistedGroupIds.size===this.whitelistedGroups.length && this.whitelistedGroups.every(group=>this.oldWhitelistedGroupIds.has(group.id));

		return this.addChannels.isRunning || isUnchanged;
	}

	constructor(){
		super(...arguments);
		this.fetchTeamsColumnRows.perform();
		this.constructColumns();
	}

	constructColumns(){
		const columnsArr = CHANNELS_COLUMNS_LIST(this.intl);
		columnsArr.forEach(column=>{
			const columnObj = new Column(column);
			if(column.name==='channels'){
				columnObj.loadingTask = this.updateChannelsColumnRows;
			}
			this.columnsList.push(columnObj);
		})
	}

	@action
	onRowSelect(column, row){
		if(column.name==='teams'){
			this.updateChannelsColumnRows.perform(row[column.rowIdProperty]);
		}
		else{
			//*Using next() here as Event gets fired before getter gets updated
			next(()=>{
				if(this.showSelectionLimitError && !this.isGroupsLimitExceeded){
					this.showSelectionLimitError = false;
				}
			})
		}
	}

	@action
	async onSave(){
		if(this.isGroupsLimitExceeded){
			this.showSelectionLimitError=true;
			return;
		}

		const res = await this.addChannels.perform();
		if(res){
			this.args.toggleModal();
		}
	}

	@action
	onCloseModal(){
		this.msteamsGroups.forEach(group=>{
			if(group.hasDirtyAttributes){
				group.rollbackAttributes();
			}
		});
	}

	@(task(function *() {
		const res = yield this.store.findAll('msteams-group-parent').catch(error=>{
			console.error(error, 'unable to fetch msteams group parents');
			this.hasErrorFetchingTeams = true;
		});

		if(res?.length){
			this.groupParentsArr = res;
		}
	})) fetchMsTeamsGroupParents;

	@(task(function *(groupParentId) {
		let response={};
		let msTeamGroups = yield this.store.query('msteams-group', { id : groupParentId }).catch(error=>{
			response.hasError=true;
			console.error(error, 'unable to fetch msteams groups');
		});
		if(msTeamGroups?.length){
			response.data = msTeamGroups;
			this.store.peekRecord('msteams-group-parent', groupParentId).set('msteamsGroups', msTeamGroups);
		}
		return response;
	})) fetchMsTeamsGroups;

	@(task(function *() {
		const res = yield this.fetch.request('servicebot/whitelisted-groups?channel_type=ms_teams').catch(error=>{
			console.error(error, 'unable to fetch whitelisted-groups');
			this.hasErrorFetchingTeams = true;
		});

		if(res?.whitelisted_groups?.length){
			const groups = res.whitelisted_groups.map(group=>{
				group.msteams_group_parent_id = group.group_parent?.id;
				this.oldWhitelistedGroupIds.add(group.id);
				return group;
			})
			this.store.pushPayload({msteams_groups: groups});
		}
	})) fetchMsTeamsWhitelistedGroups;

	@(task(function *(){
		yield Promise.all([this.fetchMsTeamsGroupParents.perform(), this.fetchMsTeamsWhitelistedGroups.perform()])
		const teamsColumn=this.columnsList.find(column=>column.name==='teams');
		teamsColumn.rows=this.groupParentsArr;
	})) fetchTeamsColumnRows;

	@(task(function *(groupParentId){
		const msteamsGroupsRes = yield this.fetchMsTeamsGroups.perform(groupParentId);
		this.channelsColumn.rows = msteamsGroupsRes.data || [];
		this.channelsColumn.showError = Boolean(msteamsGroupsRes.hasError);
	})) updateChannelsColumnRows;

	@(task(function *(){
		const reqBody = {
			configs:{
				existing_whitelist_groups: [...this.oldWhitelistedGroupIds],
				new_whitelist_groups: this.whitelistedGroupIds
			}
		};

		const res = yield this.fetch.request('msteams', {method: 'PUT', body: reqBody}).catch(error=>{
			console.error(error, 'unable to add channels');
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

		if(res){
			this.flashMessages.success(this.intl.t("fs.msteams.channels_updated_successfully"));
			return res;
		}

	})).drop() addChannels;
}
