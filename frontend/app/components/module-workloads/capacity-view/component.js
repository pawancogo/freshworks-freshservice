import Component from '@glimmer/component';

import { action } from "@ember/object";
import { isPresent } from '@ember/utils';
import { tracked } from "@glimmer/tracking";



export default class ModuleWorkloadsCapacityViewComponent extends Component {

	currentView = 'week';
	@tracked isCellClick;
	@tracked selectedUserId = null;
	@tracked showManageAssignmentSlider = false;
	@tracked sliderType = null;


	@action
	toggleSlider(userId, cellClickValue, sliderType) {
		this.showManageAssignmentSlider = isPresent(userId);
		this.selectedUserId = userId;
		this.isCellClick = cellClickValue;
		this.sliderType = sliderType;
	}
}
