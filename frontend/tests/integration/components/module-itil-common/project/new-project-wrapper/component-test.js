import { resolve } from 'rsvp';
import { module, test } from 'qunit';
import Service from '@ember/service';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import NewProject from 'freshservice/tests/pages/projects/new-project';

const MOCK_WORKSPACE_SERVICE = Service.extend({
	get primaryWorkspace() {
		return { templateType: 'it' };
	}
})

const MOCK_FETCH_SERVICE = Service.extend({

	request(path) {
		let response = {};
		if(path.indexOf('freshrelease/settings/suggest_reporters') !== -1) {
			response = this.getUsers();
		} else if( path.indexOf('freshrelease/settings/list_project_templates') !== -1) {
			response = { projects: this.getTemplates(), meta: { page: '1', total: this.getTemplates().length, total_pages: 1 } };
		}
		return resolve(response);
	},

	getUsers() {
		return {
			users: [
				{
					id: 74363,
					name: "Albert Selvaraj",
					email: "albert.selvaraj@freshworks.com",
					business: false,
					avatar_url: null,
					fs_user_id: 1233209644,
					status: "unverified",
					time_zone: "Chennai",
					uuid: "327866859733650504"
				}
			],
			meta: {
				total: 1,
				total_pages: 1,
				page: "1"
			}
		}
	},

	getTemplates() {
		return [];
	}
});
const FETCH_WITH_TEMPLATES = MOCK_FETCH_SERVICE.extend({
	init() {
		this._super(...arguments)
	},

	getTemplates() {
		return [
			{ id: 1, name: 'Sample GPM 1 project', key: 'GPM1', description: 'this is the sample desc', template_flag: true, project_category: 1 },
			{ id: 2, name: 'Sample GPM 2 project', key: 'GPM2', description: null, template_flag: true, project_category: 1 },
			{ id: 11, name: 'Sample SPM 1 project', key: 'SPM1', description: 'this is the sample desc of spm', template_flag: true, project_category: 0 },
			{ id: 12, name: 'Sample SPM 2 project', key: 'SPM2', description: 'My project spm2', template_flag: true, project_category: 0 },
			{ id: 13, name: 'Sample SPM 3 project', key: 'SPM3', description: null, template_flag: true, project_category: 0 }
		]
	}
});

const STUB_BUSINESS_USER = {
	isAgent: true,
	isBusinessAgent: true,
};

module('Integration | Component | module-itil-common/project/new-project-wrapper', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function (){
		let moment = this.owner.lookup('service:moment');
		let defaultSelectedOptions = {
			"name": '',
			"startDate": moment.moment(),
			"projectCategory": "1",
			"publicWorkspace": "1",
			"endDate": moment.moment().add(10, 'days').format('YYYY-MM-DD')
		};
		this.set('defaultConfig', defaultSelectedOptions)
	});

	hooks.after(function () {
		this.owner.destroy('service:moment');
		this.owner.destroy('service:fetch');
	});

	test('it renders component', async function(assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		assert.ok(NewProject.isFormPresent, 'project form should be render');
		assert.equal(NewProject.formTitle, this.intl.t('freshrelease.new_project'), 'new project label should be present');
	});

	test('it should have business project description displayed', async function(assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		assert.ok(NewProject.businessProjectCategory, 'Business category should be present');
		assert.equal(NewProject.businessProjectCategoryInfo, this.intl.t('freshrelease.business_project_desc'), 'business project desc should be present');
	});

	test('it should show select project template section', async function(assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		assert.equal(NewProject.projectTemplateSelectionLabel, this.intl.t('freshrelease.select_project_template'), 'project template selection section should be present');
	});

	test('it should show Blank project and From template gallery under select project template section', async function(assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		assert.equal(NewProject.templateSelectionOptions.length, 2, 'blank and template from gallery options');
		assert.equal(NewProject.templateSelectionOptions.objectAt(0).option, this.intl.t('freshrelease.blank_project'), 'template selection options should be present for Blank project');
		assert.equal(NewProject.templateSelectionOptions.objectAt(1).option, this.intl.t('freshrelease.from_templates_gallery'), 'template selection options should be present for From templates gallery');
	});

	test('it should open the template slider on selecting template from gallery section', async function(assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		assert.ok(NewProject.isTemplateSliderPresent, 'should open the project template slider');
	});

	test('template slider should have two tab My template and prebuilt template', async function(assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		assert.ok(NewProject.templateSlider.isPrebuiltTemplateTabPresent, 'custom template tab should render');
		assert.ok(NewProject.templateSlider.isMyTemplateTabPresent, 'prebuild template tab should render');
	});

	test('should render empty state in my template sections', async function(assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		assert.equal(NewProject.templateSlider.myTemplateEmptyMesssage, this.intl.t('freshrelease.templates.empty_list'), 'should render the empty message');
	});

	test('prebuilt template should be default selected tab', async function(assert) {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		assert.ok(NewProject.templateSlider.isPrebuildTemplateTabActive, 'prebuilt templates tab should be active');
		assert.notOk(NewProject.templateSlider.isMyTemplateTabActive, 'custom template tab should be inactive');
	});

	test('My templates should list down all the custom templates', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		assert.equal(NewProject.templateCards.length, 5, '5 template card should render in my template section');
	});

	test('should show Explore and user button on mouse hover for custom template', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		let firstCustomTemplate = NewProject.templateCards.objectAt(0);
		await firstCustomTemplate.mouseover();
		await firstCustomTemplate.mouseenter();
		assert.equal(NewProject.templateCards.objectAt(0).exploreBtnLabel, this.intl.t('fs.common.explore'), 'should have explore buttton rendered');
		assert.true(NewProject.templateCards.objectAt(0).exploreBtnHref.indexOf('/a/project_management/ws/GPM1') !== -1, 'should have expore href for spm1 project template');
		assert.equal(NewProject.templateCards.objectAt(0).useBtnLabel, this.intl.t('fs.common.select'), 'should have use buttton rendered');
	});

	test('should show Explore and user button on mouse hover for all custom template', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		let templateCards = NewProject.templateCards;
		let card1 = templateCards.objectAt(0);
		await card1.mouseover();
		await card1.mouseenter();
		assert.equal(card1.exploreBtnLabel, this.intl.t('fs.common.explore'), 'should have explore buttton rendered');
		assert.equal(card1.useBtnLabel, this.intl.t('fs.common.select'), 'should have use buttton rendered');

		let card2 = templateCards.objectAt(0);
		await card2.mouseover();
		await card2.mouseenter();
		assert.equal(card2.exploreBtnLabel, this.intl.t('fs.common.explore'), 'should have explore buttton rendered');
		assert.equal(card2.useBtnLabel, this.intl.t('fs.common.select'), 'should have use buttton rendered');
	});

	test('should render name and desc for custom template in my template sections', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		let firstCustomTemplate = NewProject.templateCards.objectAt(0);
		assert.equal(firstCustomTemplate.templateName, 'Sample GPM 1 project', 'template name should be Sample GPM 1 project');
		assert.equal(firstCustomTemplate.templateDesc, 'this is the sample desc', 'template name should be this is the sample desc');
	});

	test('should set the selected template on clicking on use button in custom template', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		let templateCard = NewProject.templateCards.objectAt(3);
		await templateCard.mouseover();
		await templateCard.mouseenter();
		assert.equal(templateCard.useBtnLabel, this.intl.t('fs.common.select'), 'should have use buttton rendered');
		await templateCard.useBtnClick();
	});

	test('clicking on use should close the template slider', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		let templateCard = NewProject.templateCards.objectAt(3);
		await templateCard.mouseover();
		await templateCard.mouseenter();
		await templateCard.useBtnClick();
		assert.notOk(NewProject.isTemplateSliderPresent, 'should close the slider on use template btn action');
	});

	test('select template should show in project creation page', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
	await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		let templateCard = NewProject.templateCards.objectAt(3);
		await templateCard.mouseover();
		await templateCard.mouseenter();
		await templateCard.useBtnClick();
		assert.equal(NewProject.formSelectedTemplate.templateName, 'Sample SPM 2 project', 'template name should be Sample SPM 2 project');
		assert.equal(NewProject.formSelectedTemplate.templateDesc, 'My project spm2', 'template name should be My project spm2');
	});

	test('should show no description text, if template does not have description', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);

		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		let templateCard = NewProject.templateCards.objectAt(1);
		assert.equal(templateCard.templateName, 'Sample GPM 2 project', 'template name should be Sample GPM 2 project in template slider');
		assert.notOk(templateCard.isTemplateDescPresent, 'template-descrption should not present in DOM');
		assert.equal(templateCard.emptyDesc, this.intl.t('freshrelease.no_description'), 'empty description should render');

		await templateCard.mouseover();
		await templateCard.mouseenter();
		await templateCard.useBtnClick();

		assert.equal(NewProject.formSelectedTemplate.templateName, 'Sample GPM 2 project', 'template name should be Sample GPM 2 project in project creation form');
		assert.notOk(NewProject.formSelectedTemplate.isTemplateDescPresent, 'template-descrption should not present in DOM for selected template in project creation form');
		assert.equal(NewProject.formSelectedTemplate.emptyDesc, this.intl.t('freshrelease.no_description'), 'empty description should render');
	});

	test('should list the department in prebuilt template tab', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let departmentList = NewProject.departmentList;
		let actualDepartmentOrder = [this.intl.t('fs.project_management.prebuilt_templates.it_and_opertaions.title'),
									this.intl.t('fs.project_management.prebuilt_templates.hr.title'),
									this.intl.t('fs.project_management.prebuilt_templates.finance.title'),
									this.intl.t('fs.project_management.prebuilt_templates.legal.title')];
		assert.equal(departmentList.length, 4, '4 department category should render');
		departmentList.forEach((department, index) => {
			assert.equal(department.accordion.name, actualDepartmentOrder[index], `department in postion ${index + 1} should be ${actualDepartmentOrder[index]}`);
		});
	});

	test('click on the department name should expand and collapse the project templates in prebuilt template tab', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let softwareDevelopment = NewProject.departmentList.objectAt(1); // 2nd accordion item in sortwareDevelopment department
		assert.notOk(softwareDevelopment.accordion.isExpanded, 'by default should in collapsed state');
		await softwareDevelopment.accordion.toggle();
		assert.ok(softwareDevelopment.accordion.isExpanded, 'should be expanded state on click');
		await softwareDevelopment.accordion.toggle();
		assert.notOk(softwareDevelopment.accordion.isExpanded, 'should be in collapsed state on toggleing again');
	});

	test('should show list of templates of the It & operation department on expand', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let itAndOperations = NewProject.departmentList.objectAt(0);
		assert.notOk(itAndOperations.accordion.isExpanded, 'by default should in collapsed state');
		await itAndOperations.accordion.toggle(); // toggle the accordion( collapsed -> expand)
		assert.equal(itAndOperations.prebuilTemplateCards.length, 3, '3 template of the IT and Operation departement');
	});

	test('should show preview and use button for prebuilt templates on hover', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let itAndOperations = NewProject.departmentList.objectAt(0);
		await itAndOperations.accordion.toggle();
		let firstPrebuiltTemplate = itAndOperations.prebuilTemplateCards.objectAt(0);
		await firstPrebuiltTemplate.mouseover();
		await firstPrebuiltTemplate.mouseenter();
		assert.equal(firstPrebuiltTemplate.previewBtnLabel, this.intl.t('fs.common.preview'), 'should have preview buttton rendered');
		assert.equal(firstPrebuiltTemplate.useBtnLabel, this.intl.t('fs.common.select'), 'should have use buttton rendered');
	});

	test('should show prebuilt template details in slider on clicking on preview button', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		const PrebuiltTemplateDetails = {
			id: 'new_software_rollout',
			name: 'fs.project_management.prebuilt_templates.it_and_opertaions.new_software_rollout.title',
			project_category: 1,
			icon: 'new_app_development',
			description: 'fs.project_management.prebuilt_templates.it_and_opertaions.new_software_rollout.description'
		};
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let itAndOperations = NewProject.departmentList.objectAt(0);
		await itAndOperations.accordion.toggle();
		let firstPrebuiltTemplate = itAndOperations.prebuilTemplateCards.objectAt(0);
		await firstPrebuiltTemplate.mouseover();
		await firstPrebuiltTemplate.mouseenter();
		await firstPrebuiltTemplate.previewBtnClick();
		let bpfeaturesList = [this.intl.t('freshrelease.task_lists'),
							  this.intl.t('freshrelease.kanban_board'),
							  this.intl.t('freshrelease.time_tracking'),
							  this.intl.t('freshrelease.workflows')];

		//*Assert using "includes" with translation key temporarily, as there is an issue with intl service intermittently returning "Missing translations" messages.
		assert.ok(NewProject.templatePreviewModal.title.includes(PrebuiltTemplateDetails.name), `${PrebuiltTemplateDetails.name} should render as title`);
		assert.ok(NewProject.templatePreviewModal.description.includes(PrebuiltTemplateDetails.description), `${PrebuiltTemplateDetails.description} should render as desc`);

		let renderFeatureList = NewProject.templatePreviewModal.renderFeatureList;
		renderFeatureList.forEach((feature, index) => {
			assert.equal(feature.name, bpfeaturesList[index], `should render for bussiness project feature ${bpfeaturesList[index]}`);
		});
		assert.ok(NewProject.templatePreviewModal.saveBtnLabel, 'Select template' ,'should render Use template button button');
	});

	// will uncomment once new app is fixed
	// test('should render features list of software category prebuilt template', async function(assert) {
	// 	this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
	// 	await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
	// 	await NewProject.fromTemplateRadio();
	// 	await NewProject.templateSlider.prebuiltTemplatTabClick();
	// 	let softwareDevelopment = NewProject.departmentList.objectAt(1);
	// 	await softwareDevelopment.accordion.toggle();
	// 	let firstPrebuiltTemplate = softwareDevelopment.prebuilTemplateCards.objectAt(0);
	// 	await firstPrebuiltTemplate.mouseover();
	// 	await firstPrebuiltTemplate.mouseenter();
	// 	await firstPrebuiltTemplate.previewBtnClick();

	// 	let actualTemplateDetails = {
	// 		id: 'new_app_development',
	// 		name: 'New app development',
	// 		project_category: 0,
	// 		icon: 'new_app_development',
	// 		description: 'Thinking about building a new app? Use this template to easily get started.'
	// 	};
	// 	let spfeaturesList = ['Sprints', 'Test cases', 'Bug tracking', 'Version tracking'];
	// 	assert.equal(NewProject.templatePreviewModal.title, actualTemplateDetails.name, `${actualTemplateDetails.name} should render as title`);
	// 	assert.equal(NewProject.templatePreviewModal.description, actualTemplateDetails.description, `${actualTemplateDetails.description} should render as desc`);

	// 	let renderFeatureList = NewProject.templatePreviewModal.renderFeatureList;
	// 	renderFeatureList.forEach((feature, index) => {
	// 		assert.equal(feature.name, spfeaturesList[index], `should render for bussiness project feature ${spfeaturesList[index]}`);
	// 	});
	// });

	test('should go back to prebuilt template list on cancel action in preview details page', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let itAndOperations = NewProject.departmentList.objectAt(0);
		await itAndOperations.accordion.toggle();
		let firstPrebuiltTemplate = itAndOperations.prebuilTemplateCards.objectAt(0);
		await firstPrebuiltTemplate.mouseover();
		await firstPrebuiltTemplate.mouseenter();
		await firstPrebuiltTemplate.previewBtnClick();
		await NewProject.templatePreviewModal.backBtnClick();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let departmentList = NewProject.departmentList;
		assert.equal(departmentList.length, 4, '4 department category should render in list page');
	});

	test('use template action should select and set the template into project form and close the template slider', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		const PrebuiltTemplateDetails = {
			id: 'new_software_rollout',
			name: 'fs.project_management.prebuilt_templates.it_and_opertaions.new_software_rollout.title',
			project_category: 1,
			icon: 'new_app_development',
			description: 'fs.project_management.prebuilt_templates.it_and_opertaions.new_software_rollout.description'
		};
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let itAndOperations = NewProject.departmentList.objectAt(0);
		await itAndOperations.accordion.toggle();
		let firstPrebuiltTemplate = itAndOperations.prebuilTemplateCards.objectAt(0);
		await firstPrebuiltTemplate.mouseover();
		await firstPrebuiltTemplate.mouseenter();
		await firstPrebuiltTemplate.previewBtnClick();
		await NewProject.templatePreviewModal.saveBtnClick();
		//*Assert using "includes" with translation key temporarily, as there is an issue with intl service intermittently returning "Missing translations" messages.
		assert.ok(NewProject.formSelectedTemplate.templateName.includes(PrebuiltTemplateDetails.name), `template name should be ${PrebuiltTemplateDetails.name}`);
		assert.ok(NewProject.formSelectedTemplate.templateDesc.includes(PrebuiltTemplateDetails.description), `template desc should be ${PrebuiltTemplateDetails.name}`);
	});

	test('should close present in template slider', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		assert.ok(NewProject.templateSlider.closeBtn.isPresent, 'should present the close button');
	});

	test('should close the slider on clicking close icon, select the blank project in create page', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		assert.ok(NewProject.templateSlider.closeBtn.isPresent, 'should present the close button');
		await NewProject.templateSlider.closeBtn.click();
		await NewProject.blankTemplateRadio();
		assert.ok(NewProject.isBlankTemplateRadioChecked, 'blank project should be checked');
		assert.notOk(NewProject.isFromTemplateRadioChecked, 'template gallery radion should be unchecked');
	});

	test('should open the template slider on closing and slecting the template gallery radio', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		assert.ok(NewProject.isTemplateSliderPresent, 'should open the project template slider');
		await NewProject.templateSlider.closeBtn.click();
		assert.notOk(NewProject.isTemplateSliderPresent, 'should close the slider on close btn action');
		await NewProject.fromTemplateRadio();
		assert.ok(NewProject.isTemplateSliderPresent, 'should open the project template slider again');
	});

	test('change template link should be enable on selecting custom template', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		let templateCard = NewProject.templateCards.objectAt(3); // select 4th custom template
		await templateCard.mouseover();
		await templateCard.mouseenter();
		await templateCard.useBtnClick();
		assert.ok(NewProject.changeTemplateBtn.isPresent, 'should have change template link');
	});

	test('on change template action should open slider with customer template tab selected', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.myTemplateTabClick();
		let templateCard = NewProject.templateCards.objectAt(3); // select 4th custom template
		await templateCard.mouseover();
		await templateCard.mouseenter();
		await templateCard.useBtnClick(); // use template action
		await NewProject.changeTemplateBtn.click();
		assert.ok(NewProject.isTemplateSliderPresent, 'should open the project template slider');
		assert.true(NewProject.templateSlider.isMyTemplateTabActive, 'custom templates tab should be active');
	});

	test('should be able to select different template form change template flow', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		assert.ok(NewProject.isTemplateSliderPresent, 'should open the project template slider');
		await NewProject.templateSlider.myTemplateTabClick();
		let templateCard = NewProject.templateCards.objectAt(3);
		await templateCard.mouseover();
		await templateCard.mouseenter();
		await templateCard.useBtnClick(); // use template action
		assert.equal(NewProject.formSelectedTemplate.templateName, 'Sample SPM 2 project', 'template name should be Sample SPM 2 project');
		assert.equal(NewProject.formSelectedTemplate.templateDesc, 'My project spm2', 'template name should be My project spm2');
		await NewProject.changeTemplateBtn.click();
		assert.ok(NewProject.isTemplateSliderPresent, 'should open the project template slider');
		assert.true(NewProject.templateSlider.isMyTemplateTabActive, 'custom templates tab should be active');
		templateCard = NewProject.templateCards.objectAt(0);
		await templateCard.mouseover();
		await templateCard.mouseenter();
		await templateCard.useBtnClick();
		let expectedTemplateData = { id: 1, name: 'Sample GPM 1 project', key: 'GPM1', description: 'this is the sample desc', template_flag: true, project_category: 1 };
		assert.equal(NewProject.formSelectedTemplate.templateName, expectedTemplateData.name, `template name should be ${expectedTemplateData.name}`);
		assert.equal(NewProject.formSelectedTemplate.templateDesc, expectedTemplateData.description,`template description should be ${expectedTemplateData.description}`);

	});

	test('change template link should be enable on selecting prebuilt template', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let itAndOperations = NewProject.departmentList.objectAt(0);
		await itAndOperations.accordion.toggle();
		let firstPrebuiltTemplate = itAndOperations.prebuilTemplateCards.objectAt(0);
		await firstPrebuiltTemplate.mouseover();
		await firstPrebuiltTemplate.mouseenter();
		await firstPrebuiltTemplate.useBtnClick();
		assert.ok(NewProject.changeTemplateBtn.isPresent, 'should have change template link button');
	});

	test('change template action open slider for prebuilt templates and open the selected accordion', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let itAndOperations = NewProject.departmentList.objectAt(0);
		await itAndOperations.accordion.toggle();
		let firstPrebuiltTemplate = itAndOperations.prebuilTemplateCards.objectAt(0);
		await firstPrebuiltTemplate.mouseover();
		await firstPrebuiltTemplate.mouseenter();
		await firstPrebuiltTemplate.useBtnClick();
		await NewProject.changeTemplateBtn.click();
		assert.true(NewProject.templateSlider.isPrebuildTemplateTabActive, 'my templates tab should be active');
		let earlierSelectedDepartment = NewProject.departmentList.objectAt(0);
		assert.ok(earlierSelectedDepartment.accordion.isExpanded, 'by default should in collapsed state');
	});

	test('should be able to select blank project, empty and existing prior my template selection', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		assert.ok(NewProject.isTemplateSliderPresent, 'should open the project template slider');
		await NewProject.templateSlider.myTemplateTabClick();
		let templateCard = NewProject.templateCards.objectAt(3);
		await templateCard.mouseover();
		await templateCard.mouseenter();
		await templateCard.useBtnClick(); // use template action
		assert.equal(NewProject.formSelectedTemplate.templateName, 'Sample SPM 2 project', 'template name should be Sample SPM 2 project');
		assert.equal(NewProject.formSelectedTemplate.templateDesc, 'My project spm2', 'template name should be My project spm2');
		await NewProject.blankTemplateRadio();
		assert.notOk(NewProject.formSelectedTemplate.isPresent, 'selected template should not be available in DOM');
	});

	test('should be able to select blank project, empty and existing prior prebuilt template selection', async function(assert) {
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		const PrebuiltTemplateDetails = {
			id: 'new_software_rollout',
			name: 'fs.project_management.prebuilt_templates.it_and_opertaions.new_software_rollout.title',
			project_category: 1,
			icon: 'new_app_development',
			description: 'fs.project_management.prebuilt_templates.it_and_opertaions.new_software_rollout.description'
		};
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);

		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let itAndOperations = NewProject.departmentList.objectAt(0);
		await itAndOperations.accordion.toggle();
		let firstPrebuiltTemplate = itAndOperations.prebuilTemplateCards.objectAt(0);
		await firstPrebuiltTemplate.mouseover();
		await firstPrebuiltTemplate.mouseenter();
		await firstPrebuiltTemplate.useBtnClick();
		//*Assert using "includes" with translation key temporarily, as there is an issue with intl service intermittently returning "Missing translations" messages.
		assert.ok(NewProject.formSelectedTemplate.templateName.includes(PrebuiltTemplateDetails.name), `template name should be ${PrebuiltTemplateDetails.name}`);
		assert.ok(NewProject.formSelectedTemplate.templateDesc.includes(PrebuiltTemplateDetails.description), `template desc should be ${PrebuiltTemplateDetails.name}`);
		await NewProject.blankTemplateRadio();
		assert.notOk(NewProject.formSelectedTemplate.isPresent, 'selected template should not be available in DOM');
	});

	test('it should open the template slider on selecting template from gallery section for business agent', async function(assert) {
		stubCurrentUser(STUB_BUSINESS_USER);
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		assert.ok(NewProject.isTemplateSliderPresent, 'should open the project template slider');
	});

	test('should list only hr, finance and legal prebuilt templates for business agent', async function(assert) {
		stubCurrentUser(STUB_BUSINESS_USER);
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let departmentList = NewProject.departmentList;
		let actualDepartmentOrder = [this.intl.t('fs.project_management.prebuilt_templates.hr.title'),
									this.intl.t('fs.project_management.prebuilt_templates.finance.title'),
									this.intl.t('fs.project_management.prebuilt_templates.legal.title')];
		assert.equal(departmentList.length, 3, '3 department category should render');
		departmentList.forEach((department, index) => {
			assert.equal(department.accordion.name, actualDepartmentOrder[index], `department in postion ${index + 1} should be ${actualDepartmentOrder[index]}`);
		});
	});
	
	test('should list only hr, finance and legal prebuilt templates for esm cloud type account', async function(assert) {
		assert.expect(4);
		stubCurrentAccount({ isEsmCloudType: true });
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let departmentList = NewProject.departmentList;
		let actualDepartmentOrder = [this.intl.t('fs.project_management.prebuilt_templates.hr.title'),
									this.intl.t('fs.project_management.prebuilt_templates.finance.title'),
									this.intl.t('fs.project_management.prebuilt_templates.legal.title')];
		assert.equal(departmentList.length, 3, '3 department category should render');
		departmentList.forEach((department, index) => {
			assert.equal(department.accordion.name, actualDepartmentOrder[index], `department in postion ${index + 1} should be ${actualDepartmentOrder[index]}`);
		});
	});

	test('it should not show it&Operations templates for the business agent of the IT primary workspaces', async function(assert) {
		stubCurrentUser(STUB_BUSINESS_USER);
		this.owner.register('service:fetch', FETCH_WITH_TEMPLATES);
		this.owner.register('service:workspaces', MOCK_WORKSPACE_SERVICE);
		await render(hbs`<ModuleItilCommon::Project::NewProjectWrapper @config = {{this.defaultConfig}}/>`);
		await NewProject.fromTemplateRadio();
		await NewProject.templateSlider.prebuiltTemplatTabClick();
		let departmentList = NewProject.departmentList;
		let actualDepartmentOrder = [this.intl.t('fs.project_management.prebuilt_templates.hr.title'),
									this.intl.t('fs.project_management.prebuilt_templates.finance.title'),
									this.intl.t('fs.project_management.prebuilt_templates.legal.title')];
		assert.equal(departmentList.length, 3, '3 department category should render');
		departmentList.forEach((department, index) => {
			assert.equal(department.accordion.name, actualDepartmentOrder[index], `department in postion ${index + 1} should be ${actualDepartmentOrder[index]}`);
		});
	});
});
