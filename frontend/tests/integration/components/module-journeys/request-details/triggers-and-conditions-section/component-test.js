import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { htmlSafe } from '@ember/template';
import TriggersAndConditions from 'freshservice/tests/pages/components/module-journey/triggers-and-conditions';

module('Integration | Component | module-journeys/request-details/triggers-and-conditions-section', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.intl = this.owner.lookup('service:intl');
		const activityJson = this.server.create('journey-request-activity', 'withEmailData', 'withTrigger', 'withConditions');
		this.store.pushPayload({ 'journey-request-activity': activityJson });
		this.activity = this.store.peekRecord('journey-request-activity', activityJson.id);
		this.trigger = htmlSafe(this.intl.t("fs.journeys.journey_requests.activities.trigger_info", { activity_title: this.activity.trigger.activity_title }));
		this.conditions = this.activity.conditions.conditions;
	});

	hooks.afterEach(async function () {
		await this.store.unloadAll();
		this.owner.destroy('service:store');
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleJourneys::RequestDetails::TriggersAndConditionsSection 
				@trigger    = {{this.trigger}}
				@conditions = {{this.conditions}}
      />
    `);
	}

	test('it renders the trigger information for the activity', async function (assert) {
		assert.expect(2);
		await renderComponent();

		assert.equal(TriggersAndConditions.triggerSectionHeading, this.intl.t('fs.journeys.journey_requests.trigger'), "Triggers sub section heading is present");

		const triggerActivityTitle = this.activity.trigger.activity_title;
		assert.equal(TriggersAndConditions.triggerInfo, this.intl.t('fs.journeys.journey_requests.activities.trigger_info', { activity_title: triggerActivityTitle }), "Trigger information for the activity is present");
	});

	test('it renders the activity based trigger conditions for the activity', async function (assert) {
		assert.expect(5);
		await renderComponent();

		assert.equal(TriggersAndConditions.conditionsSectionHeading, this.intl.t('fs.journeys.journey_requests.conditions'), "Conditions sub section heading is present");

		const activityConditionElem = TriggersAndConditions.conditions.objectAt(0);
		const activityCondition = this.activity.conditions.conditions[0];
		assert.equal(activityConditionElem.type, this.intl.t('fs.journeys.journey_requests.activity_headers.activity'), "'Activity' is present as condition type");

		assert.equal(activityConditionElem.title, activityCondition.activity_title, "Activity title is present");

		assert.equal(activityConditionElem.operator, `${activityCondition.key} ${this.intl.t(`fs.common.operators.${activityCondition.operator}`)}`, "Activity condition operator is present");

		assert.equal(activityConditionElem.value.length, 3, "Multiple condition values are present");
	});

	test('it renders the phase based trigger conditions for the activity', async function (assert) {
		assert.expect(4);
		await renderComponent();

		const phaseConditionElem = TriggersAndConditions.conditions.objectAt(1);
		const phaseCondition = this.activity.conditions.conditions[1];
		assert.equal(phaseConditionElem.type, this.intl.t('fs.journeys.journey_requests.activity_headers.phase'), "'Phase' is present as condition type");

		assert.equal(phaseConditionElem.title, phaseCondition.phase_title, "Phase title is present");

		assert.equal(phaseConditionElem.operator, `${phaseCondition.key} ${this.intl.t(`fs.common.operators.${phaseCondition.operator}`)}`, "Phase condition operator is present");

		assert.equal(phaseConditionElem.valueText, phaseCondition.value, "Single condition value 'Open' is present");
	});

	test('it renders the form field based trigger conditions for the activity', async function (assert) {
		assert.expect(4);
		await renderComponent();

		const fieldConditionElem = TriggersAndConditions.conditions.objectAt(2);
		const fieldCondition = this.activity.conditions.conditions[2];
		assert.equal(fieldConditionElem.type, this.intl.t('fs.journeys.journey_requests.field_value'), "'Field value' is present as condition type");

		assert.equal(fieldConditionElem.title, fieldCondition.field_label, "Field label is present");

		assert.equal(fieldConditionElem.operator, `${this.intl.t(`fs.common.operators.${fieldCondition.operator}`)}`, "Field condition operator is present");

		assert.equal(fieldConditionElem.valueText, fieldCondition.value, "Single condition value 'USA' is present");
	});
});
