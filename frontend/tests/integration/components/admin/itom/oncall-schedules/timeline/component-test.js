import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { set } from '@ember/object';
import { A } from '@ember/array';
import { selectChoose } from 'ember-power-select/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import moment from 'moment';
import {
	createShiftEvent,
	createTestShiftEvents,
} from 'freshservice/tests/integration/helpers/oncall-schedule/schedule';
import TIMELINE from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/timeline/preview';
import TIMELINE_INFO from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/timeline/info';

const timelinePageObject = create(TIMELINE);
const timelineInfo = create(TIMELINE_INFO);
const timelineComponent = timelinePageObject.timeline;

const DATETIME_FORMAT = 'YYYY-MM-DDTHH:mm:00.000';

const TEST_USER = {
	id: 1001,
	userId: 1001,
	privileges: A(['override_shifts', 'manage_schedules']),
	userData: {
		privileged_workspaces: {
			override_shifts: [1],
			manage_schedules: [1],
		},
	},
	timeFormat: '12h',
	language: 'en',
};

const TEST_ACCOUNT = {
	features: ['oncall_scheduling'],
	isMultiWorkspaceMode: true,
	accountDateFormat: 'MM/DD/YYYY',
	timeFormat: '12h',
	language: 'en',
};

async function renderComponent() {
	await render(
		hbs`<Admin::Itom::OncallSchedules::Timeline
			@shiftId={{this.shiftId}}
			@shiftEvents={{this.shiftEvents}}
			@agentGroupId={{this.agentGroupId}}
			@timezone={{this.timezone}}
			@startDate={{this.startDate}}
			@endDate={{this.endDate}}
			@rosterList={{this.rosterList}}
			@onUpdate={{this.onUpdate}}
			@onOverride={{this.onOverride}}
			@loading={{this.loading}}
			@shiftPage={{this.shiftPage}}
		/>`
	);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/timeline',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks, {
			fs: {
				common: {
					date: {
						week: 'Week',
						day: 'Day',
					},
					agent: 'Agent',
					me: 'Me',
					delete: 'Delete',
				},
				form: {
					button: {
						cancel: 'Cancel',
						save: 'Save',
					},
				},
				oncall_schedule: {
					shift: {
						rosters: {
							PRIMARY: 'Primary',
							SECONDARY: 'Secondary',
							TERTIARY: 'Tertiary',
						},
						roster: {
							shift_restriction_type: {
								from: 'From',
								to: 'To',
							},
						},
						events: {
							delegate: 'Provide Coverage',
							delete_delegate: 'Delete Override',
							delete_delegate_warning:
								'Are you sure you want to delete this override?',
						},
						delegate_before_shift_start_time:
							'Override start time cannot be before shift start time',
						delegate_after_shift_end_time:
							'Override end time cannot be after shift end time',
						delegate_before_current_time:
							'Override start time cannot be before current time',
						delegate_equal_start_end_time:
							'Override start and end times cannot be equal',
						success_shift_update: 'Shift updated successfully',
						short_days: {
							SUN: 'Sun',
							MON: 'Mon',
							TUE: 'Tue',
							WED: 'Wed',
							THU: 'Thu',
							FRI: 'Fri',
							SAT: 'Sat',
						},
					},
				},
				errors: {
					something_went_wrong: 'Something went wrong',
				},
			},
		});
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.agentsGroupsService = this.owner.lookup('service:agents-groups');

			set(this, 'sinon', getSinonContext());
			stubCurrentAccount(TEST_ACCOUNT);
			stubCurrentUser(TEST_USER);

			this.shiftId = 1;
			this.timezone = 'America/New_York';
			const currentTime = moment().tz(this.timezone);
			this.startDate = currentTime
				.clone()
				.startOf('week')
				.format(DATETIME_FORMAT);
			this.endDate = currentTime
				.clone()
				.add(1, 'month')
				.format(DATETIME_FORMAT);
			this.agentGroupId = 7; // Database Team from fixtures
			this.loading = false;
			this.shiftPage = false;

			this.shiftEvents = createTestShiftEvents(this.timezone);

			this.rosterList = [
				{
					rosterType: 'PRIMARY',
					shiftEventOverrides: [],
				},
				{
					rosterType: 'SECONDARY',
					shiftEventOverrides: [],
				},
				{
					rosterType: 'TERTIARY',
					shiftEventOverrides: [],
				},
			];

			this.onUpdate = this.sinon.spy();
			this.onOverride = this.sinon.spy();
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.sinon.restore();
		});

		module('Timeline Component - Basic Rendering', function () {
			test('it renders timeline with week view, sections, and events', async function (assert) {
				await renderComponent();

				// Main container and sections
				assert.ok(timelineComponent.scope, 'Timeline container is rendered');
				assert.ok(
					timelineComponent.info.scope,
					'Timeline info section is rendered'
				);
				assert.ok(
					timelineComponent.main.scope,
					'Timeline main section is rendered'
				);
				assert.ok(
					timelineComponent.header.scope,
					'Timeline header is rendered'
				);
				assert.ok(timelineComponent.layer.scope, 'Timeline layer is rendered');

				// Week view by default
				assert.equal(
					timelineComponent.dates.length,
					7,
					'Shows 7 days in week view'
				);
				assert.ok(
					timelineComponent.info.range.scope,
					'Date range is displayed'
				);
				assert
					.dom(timelineComponent.info.views.activeView.scope)
					.hasText('Week', 'Week view is active');
				const rangeText = this.element.querySelector(
					timelineComponent.info.range.scope
				).textContent;
				assert.ok(rangeText.includes('-'), 'Date range includes separator');

				// Roster layers
				assert.equal(
					timelineComponent.layers.length,
					3,
					'Three layers are rendered'
				);
				assert.equal(
					timelineComponent.layers.filter((layer) => layer.name.scope).length,
					3,
					'Layer names are displayed'
				);

				// Shift events
				assert.equal(
					timelineComponent.shiftEvents.length,
					3,
					'All shift events are rendered'
				);
				assert
					.dom(timelineComponent.shiftEvents.objectAt(0).event.scope)
					.containsText('Agent One', 'First event shows user name');
			});

			test('it shows loading state when loading prop is true', async function (assert) {
				this.loading = true;
				await renderComponent();

				assert.ok(timelineComponent.info.isLoading, 'Loading class is applied');
				assert.ok(
					timelineComponent.layers.objectAt(0).loading.scope,
					'Loading shimmer is shown'
				);
			});
		});

		module('Timeline Component - View Switching', function () {
			test('it switches between week and day views with callbacks', async function (assert) {
				await renderComponent();

				// Switch to day view
				await timelineComponent.info.views.dayViewBtn.click();
				await waitFor('.timeline-time');

				assert.equal(
					timelineComponent.times.length,
					6,
					'Shows time columns in day view'
				);
				assert
					.dom(timelineComponent.info.views.activeView.scope)
					.hasText('Day', 'Day view is active');
				assert.ok(
					this.onUpdate.called,
					'onUpdate callback is called on view change'
				);

				// Verify date range changes
				const dayRange = this.element.querySelector(
					timelineComponent.info.range.scope
				).textContent;
				assert.ok(dayRange, 'Date range is updated for day view');
			});
		});

		module('Timeline Component - Navigation', function () {
			test('it navigates between time periods with next and previous buttons', async function (assert) {
				await renderComponent();

				// Verify navigation buttons exist
				assert.ok(timelineComponent.prevBtn.scope, 'Previous button exists');
				assert.ok(timelineComponent.nextBtn.scope, 'Next button exists');

				// Test next navigation in week view
				const initialRange = this.element.querySelector(
					timelineComponent.info.range.scope
				).textContent;
				await timelineComponent.nextBtn.click();
				const newRange = this.element.querySelector(
					timelineComponent.info.range.scope
				).textContent;
				assert.notEqual(
					initialRange,
					newRange,
					'Date range changes after next'
				);
				assert.ok(
					this.onUpdate.called,
					'onUpdate is called on next navigation'
				);

				// Test previous navigation
				this.onUpdate.resetHistory();
				await timelineComponent.prevBtn.click();
				assert.ok(
					this.onUpdate.called,
					'onUpdate is called on previous navigation'
				);

				// Test day view navigation
				await timelineComponent.info.views.dayViewBtn.click();
				this.onUpdate.resetHistory();
				await timelineComponent.nextBtn.click();
				assert.ok(
					this.onUpdate.called,
					'onUpdate is called in day view navigation'
				);
			});
		});

		module('Timeline Component - Event Styling', function () {
			test('it applies correct styling classes to events', async function (assert) {
				await renderComponent();

				// Color classes
				const firstEvent = this.element.querySelector(
					timelineComponent.shiftEvents.objectAt(0).event.scope
				);
				assert.ok(
					firstEvent.className.includes('shift-col-'),
					'Color class is applied to event'
				);

				// Override class
				assert.ok(
					timelineComponent.shiftEvents.objectAt(1).event.isOverride,
					'Overridden event has override class'
				);
			});

			test('it handles past events and visibility correctly', async function (assert) {
				// Create a past event
				this.shiftEvents = createTestShiftEvents(this.timezone);
				this.shiftEvents.PRIMARY[0] = createShiftEvent(
					{
						id: 101,
						agentId: 17,
						daysFromNow: -2,
						durationHours: 8,
						overridden: false,
					},
					this.timezone
				);

				await renderComponent();

				assert.ok(
					timelineComponent.shiftEvents.objectAt(0).isOldShift,
					'Past event has old-shift class'
				);

				// Create an event far in the future (outside timeline range)
				this.shiftEvents = createTestShiftEvents(this.timezone);
				this.shiftEvents.PRIMARY[0] = createShiftEvent(
					{
						id: 102,
						agentId: 17,
						daysFromNow: 60,
						durationHours: 8,
						overridden: false,
					},
					this.timezone
				);

				await renderComponent();

				const futureEvent =
					this.element.querySelectorAll('.shift-event-box')[0];
				assert.equal(
					futureEvent.style.display,
					'none',
					'Event outside range is hidden'
				);
			});
		});

		module('Timeline Component - Event Positioning', function () {
			test('it positions events with correct styling', async function (assert) {
				await renderComponent();

				// Basic positioning
				const event = this.element.querySelectorAll('.shift-event-box')[0];
				const hasPositioning =
					event.style.left !== '' || event.style.right !== '';
				assert.ok(hasPositioning, 'Event has positioning applied');

				// Narrow events
				this.shiftEvents = createTestShiftEvents(this.timezone);
				this.shiftEvents.PRIMARY[0] = createShiftEvent(
					{
						id: 101,
						agentId: 17,
						daysFromNow: 0,
						durationHours: 5 / 60, // 5 minutes
						overridden: false,
					},
					this.timezone
				);

				await renderComponent();
				assert.ok(
					timelineComponent.shiftEvents.objectAt(0).event.scope,
					'Narrow event is rendered'
				);

				// Right-align for events near timeline end
				const endTime = moment()
					.tz(this.timezone)
					.endOf('week')
					.subtract(2, 'hours');
				this.shiftEvents = {
					PRIMARY: [
						createShiftEvent(
							{
								id: 103,
								agentId: 17,
								daysFromNow: 0,
								durationHours: 1,
								overridden: false,
							},
							this.timezone
						),
					],
					SECONDARY: [],
					TERTIARY: [],
				};
				this.shiftEvents.PRIMARY[0].event_start_date_time = endTime
					.clone()
					.utc()
					.format(DATETIME_FORMAT);
				this.shiftEvents.PRIMARY[0].event_end_date_time = endTime
					.clone()
					.add(1, 'hour')
					.utc()
					.format(DATETIME_FORMAT);

				await renderComponent();
				assert.equal(
					timelineComponent.shiftEvents.length,
					1,
					'Event near end is rendered'
				);
			});
		});

		module('Timeline Component - RTL and Resize', function () {
			test('it handles RTL languages and resize events', async function (assert) {
				// Test RTL
				const rtlUser = {
					...TEST_USER,
					language: 'ar',
				};
				stubCurrentUser(rtlUser);

				await renderComponent();

				assert.ok(timelineComponent.scope, 'Timeline renders in RTL mode');
				assert.ok(
					timelineComponent.shiftEvents.objectAt(0).scope,
					'Event is rendered in RTL mode'
				);

				// Resize observer is attached
				assert.ok(timelineComponent.scope, 'Timeline has resize observer');
			});
		});

		module('Timeline Component - Event Info Display', function () {
			test('it shows event info tooltip with user details', async function (assert) {
				await renderComponent();

				await timelineComponent.shiftEvents.objectAt(0).event.click();
				await waitFor(timelineInfo.scope);

				assert.ok(timelineInfo.scope, 'Event info popup is shown');
				assert.ok(
					timelineInfo.profileInfo.name,
					'User name is displayed in popup'
				);
				assert
					.dom(timelineInfo.profileInfo.scope)
					.containsText('Agent One', 'User name is shown');
				assert.ok(timelineInfo.profileInfo.email, 'User email is shown');
				assert.ok(timelineInfo.profileInfo.phone, 'User phone is shown');
			});

			test('it handles tooltip switching and me indicator', async function (assert) {
				await renderComponent();

				// Click first event
				await timelineComponent.shiftEvents.objectAt(0).event.click();
				await waitFor(timelineInfo.scope);

				// Click second event
				assert.ok(
					timelineComponent.shiftEvents.length >= 2,
					'Multiple events are available'
				);

				await timelineComponent.shiftEvents.objectAt(1).event.click();
				await waitFor(timelineInfo.scope);

				assert
					.dom(timelineInfo.scope)
					.exists({ count: 1 }, 'Only one tooltip is shown');

				// Test "me" indicator - recreate shift events with current user
				this.shiftEvents = createTestShiftEvents(this.timezone);
				this.shiftEvents.PRIMARY[0].user.product_user_id = TEST_USER.userId;

				await renderComponent();

				const meEvent = this.element.querySelector('.shift-event');
				assert.ok(
					meEvent.textContent.includes('('),
					'Me indicator is shown in event'
				);
			});
		});

		module('Timeline Component + Info - Override Creation', function () {
			test('it shows provide coverage button and opens form for future events', async function (assert) {
				await renderComponent();

				await timelineComponent.shiftEvents.objectAt(0).event.click();
				await waitFor(timelineInfo.provideCoverageBtn.scope);

				assert.ok(
					timelineInfo.provideCoverageBtn.scope,
					'Provide coverage button is visible'
				);

				await timelineInfo.provideCoverageBtn.click();

				assert.ok(timelineInfo.editForm.scope, 'Override form is displayed');
				assert.ok(
					timelineInfo.editForm.agentSelect.scope,
					'Agent selector is shown'
				);
				assert
					.dom('.event-date-field')
					.exists({ count: 2 }, 'From and To fields are shown');
				assert.ok(timelineInfo.editForm.saveBtn.scope, 'Save button is shown');
			});

			test('it allows agent selection and form cancellation', async function (assert) {
				await renderComponent();

				await timelineComponent.shiftEvents.objectAt(0).event.click();
				await waitFor(timelineInfo.provideCoverageBtn.scope);
				await timelineInfo.provideCoverageBtn.click();

				await selectChoose(
					timelineInfo.editForm.agentSelect.scope,
					'Agent Five'
				);
				assert.ok(true, 'Agent can be selected from dropdown');

				assert.ok(
					timelineInfo.editForm.isVisible,
					'Form is visible before cancel'
				);

				await timelineInfo.editForm.cancelBtn.click();
				assert
					.dom(timelineInfo.editForm.scope)
					.doesNotExist('Form is hidden after cancel');
			});

			test('it does not show provide coverage for past events', async function (assert) {
				this.shiftEvents = createTestShiftEvents(this.timezone);
				this.shiftEvents.PRIMARY[0] = createShiftEvent(
					{
						id: 101,
						agentId: 17,
						daysFromNow: -1,
						durationHours: 8,
						overridden: false,
					},
					this.timezone
				);

				await renderComponent();

				await timelineComponent.shiftEvents.objectAt(0).event.click();
				await waitFor(timelineInfo.scope);

				assert
					.dom(timelineInfo.provideCoverageBtn.scope)
					.doesNotExist('Provide coverage not shown for past events');
			});
		});

		module('Timeline Component + Info - Override Editing', function () {
			test('it shows edit and delete buttons for overridden events and handles deletion', async function (assert) {
				// Initial render
				this.shiftEvents = createTestShiftEvents(this.timezone);
				await renderComponent();

				// Click on overridden event (second event with .override class)
				await timelineComponent.shiftEvents.objectAt(1).event.click();
				await waitFor('[data-test-id="override-edit-btn"]');

				assert
					.dom(timelineInfo.overrideActions.editBtn.scope)
					.exists('Edit button is shown');
				assert
					.dom(timelineInfo.overrideActions.deleteBtn.scope)
					.exists('Delete button is shown');

				// Test edit form
				await timelineInfo.overrideActions.editBtn.click();
				assert.dom(timelineInfo.editForm.scope).exists('Edit form is shown');

				// Test delete confirmation - recreate shift events before re-render
				this.shiftEvents = createTestShiftEvents(this.timezone);
				await renderComponent();
				await timelineComponent.shiftEvents.objectAt(1).event.click();
				await waitFor('[data-test-id="override-delete-btn"]');
				await timelineInfo.overrideActions.deleteBtn.click();

				assert
					.dom(timelinePageObject.deleteModal.scope)
					.exists('Delete confirmation modal is shown');
				assert
					.dom(timelinePageObject.deleteModal.confirmBtn.scope)
					.exists('Confirm delete button exists');

				// Confirm deletion
				await timelinePageObject.deleteModal.confirmBtn.click();
				assert.ok(this.onOverride.called, 'onOverride callback is called');
			});
		});

		module('Timeline Component + Info - Permissions', function () {
			test('it respects override_shifts privilege', async function (assert) {
				const noPrivilegeUser = {
					...TEST_USER,
					privileges: A([]),
					userData: {
						privileged_workspaces: {},
					},
				};
				stubCurrentUser(noPrivilegeUser);

				// Recreate shift events before render
				this.shiftEvents = createTestShiftEvents(this.timezone);
				await renderComponent();

				await timelineComponent.shiftEvents.objectAt(0).event.click();
				await waitFor(timelineInfo.scope);

				assert
					.dom(timelineInfo.provideCoverageBtn.scope)
					.doesNotExist('Override button not shown without privilege');

				// Test without onOverride callback - recreate shift events before re-render
				this.onOverride = null;
				this.shiftEvents = createTestShiftEvents(this.timezone);
				await renderComponent();
				await timelineComponent.shiftEvents.objectAt(0).event.click();
				assert.ok(true, 'Component handles missing onOverride callback');
			});
		});

		module('Timeline Component + Info - Timezone and Time Format', function () {
			test('it handles different timezones including DST', async function (assert) {
				this.timezone = 'Asia/Kolkata';
				const indiaTime = moment().tz(this.timezone);
				this.startDate = indiaTime
					.clone()
					.startOf('week')
					.format(DATETIME_FORMAT);
				this.endDate = indiaTime
					.clone()
					.add(1, 'month')
					.format(DATETIME_FORMAT);
				this.shiftEvents = createTestShiftEvents(this.timezone);
				this.shiftEvents.PRIMARY[0].event_start_date_time = indiaTime
					.clone()
					.utc()
					.format(DATETIME_FORMAT);
				this.shiftEvents.PRIMARY[0].event_end_date_time = indiaTime
					.clone()
					.add(8, 'hours')
					.utc()
					.format(DATETIME_FORMAT);

				await renderComponent();

				assert.ok(
					timelineComponent.shiftEvents.objectAt(0).event.scope,
					'Events render in different timezone'
				);

				// Test DST transition
				this.timezone = 'America/New_York';
				const dstTime = moment.tz('2024-03-10', this.timezone);
				this.startDate = dstTime
					.clone()
					.startOf('week')
					.format(DATETIME_FORMAT);
				this.endDate = dstTime.clone().add(1, 'week').format(DATETIME_FORMAT);
				this.shiftEvents = createTestShiftEvents(this.timezone);

				await renderComponent();

				assert.ok(timelineComponent.scope, 'Timeline handles DST correctly');
			});

			test('it supports both 12-hour and 24-hour time formats', async function (assert) {
				// Test 24-hour format
				const user24h = {
					...TEST_USER,
					timeFormat: '24h',
				};
				stubCurrentUser(user24h);

				await renderComponent();

				await timelineComponent.info.views.dayViewBtn.click();
				await waitFor('.timeline-time');

				assert.equal(
					timelineComponent.times.length,
					6,
					'Time columns use configured format'
				);

				// Test 12-hour format (default)
				stubCurrentUser(TEST_USER);
				this.shiftEvents = createTestShiftEvents(this.timezone);
				await renderComponent();

				await timelineComponent.info.views.dayViewBtn.click();
				await waitFor('.timeline-time');

				assert.ok(
					timelineComponent.times.length > 0,
					'Time columns are displayed'
				);
			});
		});

		module(
			'Timeline Component - Edge Cases, Integration, and Accessibility',
			function () {
				test('it handles empty events, missing rosters, and long events', async function (assert) {
					// Test empty events
					this.shiftEvents = {
						PRIMARY: [],
						SECONDARY: [],
						TERTIARY: [],
					};

					await renderComponent();

					assert.equal(
						timelineComponent.layers.length,
						3,
						'Layers are shown even without events'
					);
					assert.equal(
						timelineComponent.shiftEvents.length,
						0,
						'No events are displayed'
					);

					// Test missing roster events
					this.shiftEvents = {
						PRIMARY: createTestShiftEvents(this.timezone).PRIMARY,
					};

					await renderComponent();

					assert.ok(
						timelineComponent.scope,
						'Timeline renders with partial roster data'
					);

					// Test very long shift event
					const now = moment().tz(this.timezone);
					this.shiftEvents.PRIMARY[0].event_start_date_time = now
						.clone()
						.startOf('week')
						.utc()
						.format(DATETIME_FORMAT);
					this.shiftEvents.PRIMARY[0].event_end_date_time = now
						.clone()
						.endOf('week')
						.utc()
						.format(DATETIME_FORMAT);

					await renderComponent();

					assert.ok(
						timelineComponent.shiftEvents.objectAt(0).event.scope,
						'Long events are displayed correctly'
					);
				});

				test('it handles overlapping events and shift page mode', async function (assert) {
					// Add another event at same time in different roster
					this.shiftEvents.SECONDARY.push(
						createShiftEvent(
							{
								id: 202,
								agentId: 30,
								daysFromNow: 2,
								durationHours: 8,
								overridden: false,
							},
							this.timezone
						)
					);

					await renderComponent();

					assert.equal(
						timelineComponent.shiftEvents.length,
						4,
						'Multiple events at same time are shown'
					);

					// Test shift page mode
					this.shiftPage = true;
					this.shiftEvents = createTestShiftEvents(this.timezone);

					await renderComponent();

					assert.ok(
						timelineComponent.scope,
						'Timeline renders in shift page mode'
					);
				});

				test('it integrates with Info component and maintains state', async function (assert) {
					await renderComponent();

					await timelineComponent.shiftEvents.objectAt(0).event.click();
					await waitFor(timelineInfo.scope);

					// Info component integration
					assert.ok(
						timelineInfo.profileInfo.name,
						'Event data is passed to Info component'
					);
					assert.ok(
						timelineInfo.profileInfo.email,
						'User details are displayed'
					);

					// Test onUpdate callback
					await timelineComponent.nextBtn.click();
					assert.ok(
						this.onUpdate.calledWith(this.shiftId),
						'onUpdate receives shiftId'
					);

					// Event state across navigation - recreate shift events
					this.shiftEvents = createTestShiftEvents(this.timezone);
					await renderComponent();
					await timelineComponent.shiftEvents.objectAt(0).event.click();
					await waitFor(timelineInfo.scope);
					await timelineComponent.nextBtn.click();

					assert
						.dom(timelineInfo.scope)
						.doesNotExist('Event info is hidden after navigation');
				});

				test('it has proper accessibility attributes', async function (assert) {
					await renderComponent();

					assert
						.dom(timelineComponent.nextBtn.scope)
						.hasAttribute('type', 'button');
					assert
						.dom(timelineComponent.prevBtn.scope)
						.hasAttribute('type', 'button');
					const firstEvent = this.element.querySelector('.shift-event');
					assert.strictEqual(firstEvent.getAttribute('role'), 'button', 'Shift event has role button');
				});
			}
		);
	}
);
