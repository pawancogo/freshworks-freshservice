import Component from '@glimmer/component';
import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';

export default class ModuleProblemsDetailsTabsDetailsComponent extends Component {
	modulePlural = MODULE_CONFIG.modulePlural;
	module = MODULE_CONFIG.module;
}
