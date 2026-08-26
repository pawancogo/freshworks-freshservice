import ModuleServiceRequestAddSrItemSlider from "../add-sr-item-slider/component";

export default class ModuleServiceRequestAddNewChildSrAcrossWsComponent extends ModuleServiceRequestAddSrItemSlider {
	srWorkspaceFilterFieldOptions = {
		'allowClear': false,
		'optionsComponent': 'ui-components/dropdown/workspace/select-option',
		'selectedItemComponent': 'ui-components/dropdown/workspace/selected-option'
	}
}
