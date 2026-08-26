import {
	create,
	count,
	isVisible,
	fillable,
	text,
	collection,
	clickable,
	attribute,
} from 'ember-cli-page-object';

let executeScenarioModal = '.execute-scenario-modal';
let scenarios = '.execute-scenario-modal-body ul li';
let scenarioInput = '.scenario-search-input';
const firstExecuteButton =
	'.execute-scenario-modal-body li:nth-child(1) .btn.execute-btn';
const visibilityLabel =
	'.execute-scenario-modal-body li:nth-child(1) .scenario-access-label';
const newScenarioBtn =
	'.execute-scenario-modal .execute-scenario-modal-header .btn.execute-scenario-new';

export default create({
	isExecuteScenarioModalVisible: isVisible(executeScenarioModal),
	scenarioCount: count(scenarios),
	fillSearchScenario: fillable(scenarioInput),
	fetchedScenarios: collection(scenarios, {
		title: text('h2'),
	}),
	isExecutebtnVisible: isVisible(firstExecuteButton),
	clickExecuteButton: clickable(firstExecuteButton),
	visibilityText: text(visibilityLabel),
	newScenarioBtnLinkTo: attribute('href', newScenarioBtn),
});
