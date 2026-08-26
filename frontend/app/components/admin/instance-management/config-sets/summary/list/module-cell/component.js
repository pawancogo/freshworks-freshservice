import Component from '@glimmer/component';
import { MODULE_ICON } from 'freshservice/constants/admin/instance-management/module-icons';

export default class InstanceManagementConfigSetsSummaryListModuleCellComponent extends Component {

	configTypes = this.args.options.config.configTypes;

	get moduleData(){
		const moduleObj = this.configTypes.find(obj => obj.module_type === (this.args.row.moduleType || this.args.row.module_type)) || {};
		const iconName = MODULE_ICON(moduleObj.module_group || moduleObj.module_type);
		
		if(moduleObj.module_group){
			const parentLabel = moduleObj.sub_group ? moduleObj.sub_group_label : moduleObj.group_label;
			return {
				icon: iconName,
				label: `${parentLabel} - ${moduleObj.module_label}`
			}
		}
		return {
			icon: iconName,
			label: moduleObj.module_label
		}
	}
}