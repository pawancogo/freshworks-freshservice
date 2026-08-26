import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setProperties, set } from '@ember/object';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { create } from 'ember-cli-page-object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import workspace from "freshservice/utils/workspace";

import ROTATION_TYPE from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift/roster-details/rotation-type';
import {
	getScheduleData,
	getNewShiftData,
} from 'freshservice/tests/integration/helpers/oncall-schedule/schedule';

const rotationType = create(ROTATION_TYPE);

async function renderComponent() {
	await render(hbs`
		<FormFor
			@object={{this.shiftModel}}
			@class="ember-form"
			@onChange={{this.saveAction}} as |f|>
			
			<Admin::Itom::OncallSchedules::Shift::RosterDetailsTab::RosterDetails::RotationType
				@f={{f}}
				@rosterModel={{this.rosterModel}}
				@handOff={{this.handOff}}
				@businessCalender={{this.businessCalender}}
				@disableTimezoneCB={{this.disableTimezoneCB}}
				@onUpdate={{this.onUpdate}} />
		
	</FormFor>`);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/shift/roster-details-tab/roster-details/rotation-type',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');

			set(this, 'sinon', getSinonContext());
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/30');

			const schedule = await getScheduleData.call(this);
			const shift = await getNewShiftData.call(this, schedule);

			setProperties(this.dateTimeFormats, {
				currentUser: {
					timeZone: 'Chennai',
				},
			});
			set(shift, 'timezone', this.dateTimeFormats.currentUser.timeZone);

			const roster = shift.rosters.firstObject;

			setProperties(this, {
				saveAction: this.sinon.spy(),
				shiftModel: shift,
				rosterModel: roster,
				handOff: '00:00',
				businessCalender: { name: 'default' },
				disableTimezoneCB: this.sinon.spy(),
				onUpdate: this.sinon.spy(),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.destroy('service:dateTimeFormats');
			this.sinon.restore();
		});

		test('it renders rotation type form', async function (assert) {
			await renderComponent();

			assert.true(
				rotationType.rotationTypeField.isVisible,
				'Rotation type field is visible'
			);
			assert.equal(
				rotationType.hintText,
				t('fs.oncall_schedule.shift.roster.hand_off.daily', {"handOff":"00:00"}),
				'Hint text is visible'
			);
			assert.true(
				rotationType.restrictionTypeField.isVisible,
				'Restriction type field is visible'
			);
		});

		test('it should render sub rotation type field', async function (assert) {
			await renderComponent();

			await clickTrigger(rotationType.rotationTypeField.dropdown.scope);
			await rotationType.rotationTypeField.types.objectAt(1).click();

			assert.true(
				rotationType.subRotationTypeField.week.isVisible,
				'Weekly sub rotation is visible'
			);
			assert.ok(this.onUpdate.called);

			await clickTrigger(rotationType.rotationTypeField.dropdown.scope);
			await rotationType.rotationTypeField.types.objectAt(2).click();

			assert.true(
				rotationType.subRotationTypeField.custom.isVisible,
				'Custom sub rotation is visible'
			);
			assert.ok(this.onUpdate.called);

			await clickTrigger(rotationType.rotationTypeField.dropdown.scope);
			await rotationType.rotationTypeField.types.objectAt(3).click();

			assert.true(
				rotationType.subRotationTypeField.month.isVisible,
				'Monthly Sub rotation type fiels is visible'
			);
			assert.ok(this.onUpdate.called);
		});

		test('custom rotation length should not be less than 0', async function (assert) {
			await renderComponent();

			await clickTrigger(rotationType.rotationTypeField.dropdown.scope);
			await rotationType.rotationTypeField.types.objectAt(2).click();
			await rotationType.subRotationTypeField.custom.input.fillIn('-3');

			assert.notEqual(this.rosterModel.customRotationLength, '-3');
			assert.equal(this.rosterModel.customRotationLength, '1');

			assert.ok(this.onUpdate.called);

			await rotationType.subRotationTypeField.custom.input.fillIn('3');
			assert.equal(
				this.rosterModel.customRotationLength,
				'3',
				'Custom rotation length is 3'
			);

			assert.ok(this.onUpdate.called);
		});

		test('custom rotation length should default to 1 if value if value is greater than max limit', async function (assert) {
			await renderComponent();

			await clickTrigger(rotationType.rotationTypeField.dropdown.scope);
			await rotationType.rotationTypeField.types.objectAt(2).click();
			await rotationType.subRotationTypeField.custom.input.fillIn('23');
			
			assert.equal(this.rosterModel.customRotationLength, '23');
			
			await clickTrigger(rotationType.subRotationTypeField.customRotationType.dropdown.scope);
			await rotationType.subRotationTypeField.customRotationType.types.objectAt(3).click();
		
			assert.equal(this.rosterModel.customRotationLength, '1', 'Custom rotation length is changed to 1');
		});

		test('it should render different shift restriction types', async function (assert) {
			await renderComponent();

			await clickTrigger(rotationType.restrictionTypeField.dropdown.scope);
			await rotationType.restrictionTypeField.types.objectAt(1).click();

			assert.equal(
				rotationType.rotationDetails.shiftTimes.length,
				2,
				'Shift time day container is visible'
			);
			assert.true(
				rotationType.rotationDetails.addTimeBtn.isVisible,
				'Add shift time button is visible'
			);
			assert.ok(this.onUpdate.called);

			await clickTrigger(rotationType.restrictionTypeField.dropdown.scope);
			await rotationType.restrictionTypeField.types.objectAt(2).click();

			assert.equal(
				rotationType.rotationDetails.shiftTimes.length,
				2,
				'Shift time week container is visible'
			);
			assert.true(
				rotationType.rotationDetails.addTimeBtn.isVisible,
				'Add shift time button is visible'
			);
			assert.ok(this.onUpdate.called);

			await clickTrigger(rotationType.restrictionTypeField.dropdown.scope);
			await rotationType.restrictionTypeField.types.objectAt(3).click();

			assert.equal(
				rotationType.rotationDetails.businessHour.label,
				`${t('fs.oncall_schedule.shift.roster.shift_restriction_type.available_business_hour')} *`,
				'Business hour restriction type field is visible'
			);
			assert.ok(this.onUpdate.called);

			await clickTrigger(rotationType.restrictionTypeField.dropdown.scope);
			await rotationType.restrictionTypeField.types.objectAt(4).click();

			assert.equal(
				rotationType.rotationDetails.businessHour.label,
				`${t('fs.oncall_schedule.shift.roster.shift_restriction_type.available_non_business_hour')} *`,
				'Non-Business hour restriction type field is visible'
			);
			assert.ok(this.onUpdate.called);
		});

		test('add shift time button works', async function (assert) {
			await renderComponent();

			await clickTrigger(rotationType.restrictionTypeField.dropdown.scope);
			await rotationType.restrictionTypeField.types.objectAt(1).click();

			assert.equal(
				this.rosterModel.shiftTimes.length,
				1,
				'Roster shift time before update'
			);

			await rotationType.rotationDetails.addTimeBtn.click();

			assert.equal(
				rotationType.rotationDetails.shiftTimes.length,
				3,
				'Shift time added'
			);
			assert.equal(
				this.rosterModel.shiftTimes.length,
				2,
				'Roster shift time updated'
			);

			await clickTrigger(rotationType.restrictionTypeField.dropdown.scope);
			await rotationType.restrictionTypeField.types.objectAt(2).click();

			assert.equal(
				this.rosterModel.shiftTimes.length,
				1,
				'Roster shift time before update'
			);

			await rotationType.rotationDetails.addTimeBtn.click();

			assert.equal(
				rotationType.rotationDetails.shiftTimes.length,
				3,
				'Shift time added'
			);
			assert.equal(
				this.rosterModel.shiftTimes.length,
				2,
				'Roster shift time updated'
			);
		});

		test('delete shift time button works', async function (assert) {
			await renderComponent();

			await clickTrigger(rotationType.restrictionTypeField.dropdown.scope);
			await rotationType.restrictionTypeField.types.objectAt(1).click();
			await rotationType.rotationDetails.addTimeBtn.click();

			assert.equal(
				this.rosterModel.shiftTimes.length,
				2,
				'Roster shift time length'
			);

			await rotationType.rotationDetails.shiftTimes
				.objectAt(1)
				.deleteTimeBtn.click();

			assert.equal(
				rotationType.rotationDetails.shiftTimes.length,
				2,
				'Shift time deleted'
			);
			assert.equal(
				this.rosterModel.shiftTimes.length,
				1,
				'Roster shift time length'
			);
		});

		test('validation error should come in shift time', async function (assert) {
			await renderComponent();

			await clickTrigger(rotationType.restrictionTypeField.dropdown.scope);
			await rotationType.restrictionTypeField.types.objectAt(1).click();
			await clickTrigger(
				rotationType.rotationDetails.shiftTimes.objectAt(1).endTimeDropdown
					.scope
			);
			await rotationType.rotationDetails.shiftTimes
				.objectAt(1)
				.times.objectAt(0)
				.click();

			assert.true(
				rotationType.rotationDetails.customShiftTimeError.isVisible,
				'Shift time error is shown'
			);

			await clickTrigger(
				rotationType.rotationDetails.shiftTimes.objectAt(1).endTimeDropdown
					.scope
			);
			await rotationType.rotationDetails.shiftTimes
				.objectAt(1)
				.times.objectAt(6)
				.click();

			assert.false(
				rotationType.rotationDetails.customShiftTimeError.isVisible,
				'Shift time error is not shown'
			);
			assert.ok(this.onUpdate.called);
		});
	}
);
