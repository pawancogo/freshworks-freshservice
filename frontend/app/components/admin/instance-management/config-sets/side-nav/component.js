import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { MODULE_ICON } from 'freshservice/constants/admin/instance-management/module-icons';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class InstanceManagementConfigSetsSideNavComponent extends Component {
	@service currentAccount;

	@tracked selectedParent = null;

	constructor() {
		super(...arguments);
	}

	moduleIcon(name){
		return MODULE_ICON(name);
	}

	sideNavItemObj(item){
		return {
			"module_type": item.module_type,
			"module_label": item.module_label,
			"module_group": item.module_group,
			"group_label": item.group_label,
			"sub_group": item.sub_group,
			"sub_group_label":item.sub_group_label,
			"global": item.global,
			"local": item.local,
			"reorderable": item.reorderable,
			"visible": item.visible,
			"banner_label": item.banner_label,
		}
	}

	@action
	toggleItems(group){
		this.selectedParent = (group === this.selectedParent) ? null : group;
	}

	get configMetaCount(){
		return this.args.configMetaCount;
	}

	get configTypes(){
		if(this.args.configTypes.length && this.args.configTypes[0].module_type === '') // review page
			return this.args.configTypes;
		if(this.currentAccount.isSingleWsMode)
			return this.args.configTypes.filter(obj => obj.visible);
		if(!this.args.isMigratePage && this.currentAccount.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) // global ws
			return this.args.configTypes.filter(obj => obj.global && obj.visible);
		return this.args.configTypes.filter(obj => obj.local && obj.visible);	// local ws
	}

	get modulesList(){
		let modulesData = deepCloneNestedObject(this.configTypes),
			list = [],
			currentObj,
			moduleGroups = [],
			subLevels = [];

		modulesData.forEach(moduleObj => {
			if(moduleObj.module_group && !moduleGroups.includes(moduleObj.module_group)){
				let groupedModules = modulesData.filter(obj => obj.module_group === moduleObj.module_group),
					group_count = 0,
					groupLevelObj,
					subLevelModules,
					subLevelObj,
					sublevel_count;

				currentObj = this.sideNavItemObj(moduleObj);
				currentObj['modules'] = [];
				groupedModules.forEach(groupObj => {
					groupLevelObj = this.sideNavItemObj(groupObj);

					if(groupObj.sub_group && !subLevels.includes(groupObj.sub_group)){
						subLevelModules = groupedModules.filter(obj => obj.sub_group === groupObj.sub_group);
						sublevel_count = 0;
						groupLevelObj['modules'] = [];

						subLevelModules.forEach(obj => {
							subLevelObj = this.sideNavItemObj(obj);
							subLevelObj.count = this.configMetaCount[obj.module_type] || 0;
							sublevel_count = sublevel_count + subLevelObj.count;
							groupLevelObj['modules'].push(subLevelObj);
						});

						groupLevelObj.count = sublevel_count;
						group_count = group_count + sublevel_count;
						subLevels.push(groupObj.sub_group);
						currentObj['modules'].push(groupLevelObj);
					}
					else if(!groupObj.sub_group){
						groupLevelObj.count = this.configMetaCount[groupObj.module_type] || 0;
						group_count = group_count + groupLevelObj.count;
						currentObj['modules'].push(groupLevelObj);
					}
				});
				currentObj.group_count = group_count;
				list.push(currentObj);
				moduleGroups.push(moduleObj.module_group);
			}
			else if(!moduleObj.module_group){
				currentObj = this.sideNavItemObj(moduleObj);
				currentObj.count = this.configMetaCount[moduleObj.module_type];
				list.push(currentObj);
			}
		});
		return list;
	}
}
