import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { set } from '@ember/object';
import { ROSTER_TYPE_MAP } from 'freshservice/constants/admin/itom/shift';
import shift from 'freshservice/mirage/fixtures/shifts';

module('Unit | Serializer | shift', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(async function () {
		set(this, 'store', this.owner.lookup('service:store'));
	});

	function serializeRecord(shift, action) {
		return shift._internalModel
			.createSnapshot({
				adapterOptions: {
					mode: action,
				},
			})
			.serialize();
	}

	function createShiftRecord(store) {
		const shift = store.createRecord('shift', {
			name: 'shift1',
			timezone: 'Asia/Kolkata',
			startDate: '2024-02-21T00:00:00.000'
		});
		const rostersList = [];
		for (let key in ROSTER_TYPE_MAP) {
			rostersList.push(
				store.createRecord('roster', { rosterType: ROSTER_TYPE_MAP[key] })
			);
		}
		shift.rosters.pushObjects(rostersList);
		return shift;
	}

	function createMemberRecord(store, id) {
		const member = {
			user: store.createRecord('agent', { id }),
			rosterType: 'PRIMARY',
			colorCode: '#ffffff',
		};
		return store.createRecord('member', member);
	}

	test('it serializes data correctly when adapterOptions.mode is edit and there is no change in roster', function (assert) {
		const shift = createShiftRecord(this.store);
		shift.rosters.objectAt(0).initialMembers = ['17'];

		shift.rosters
			.objectAt(0)
			.members.pushObject(createMemberRecord(this.store, 17));

		const serializedRecord = serializeRecord(shift, 'edit');

		const expectedSerializedData = {
			end_date: undefined,
			name: 'shift1',
			timezone: 'Asia/Kolkata',
			start_date: '2024-02-21T00:00:00.000',
			rosters: [],
		};

		assert.deepEqual(
			serializedRecord,
			expectedSerializedData,
			'Serialized data matches expected output'
		);
	});

	test('it serializes data correctly when adapterOptions.mode is edit and there is a change in members', function (assert) {
		const shift = createShiftRecord(this.store);
		shift.rosters.objectAt(0).initialMembers = ['17', '22', '23'];

		const serializedRecord = serializeRecord(shift, 'edit');

		const expectedSerializedData = {
			end_date: undefined,
			name: 'shift1',
			timezone: 'Asia/Kolkata',
			start_date: '2024-02-21T00:00:00.000',
			rosters: [
				{
					roster_type: 'PRIMARY',
					id: null,
					rotation_type: 'DAILY',
					hand_off_day: 'MON',
					hand_off_date: 1,
					custom_rotation_type: 'HOURS',
					custom_rotation_length: 1,
					shift_restriction_type: 'TWENTY4X7',
					members: [],
					shift_times: [],
					shift_event_overrides: [],
				},
			],
		};

		assert.deepEqual(
			serializedRecord,
			expectedSerializedData,
			'Serialized data matches expected output'
		);
	});

	test('it serializes data correctly when adapterOptions.mode is edit and there is a change in member position', function (assert) {
		const shift = createShiftRecord(this.store);
		shift.rosters.objectAt(0).initialMembers = ['17', '22'];

		[22, 17].forEach((id) => {
			shift.rosters
				.objectAt(0)
				.members.pushObject(createMemberRecord(this.store, id));
		});

		const serializedRecord = serializeRecord(shift, 'edit');

		const expectedSerializedData = {
			rosters: [
				{
					members: [
						{
							user: { product_user_id: '22' },
						},
					],
				},
			],
		};

		assert.equal(
			serializedRecord.rosters[0].members[0].user.product_user_id,
			expectedSerializedData.rosters[0].members[0].user.product_user_id,
			'Serialized data matches expected output'
		);
	});

	test('it serializes data correctly when adapterOptions.mode is edit and only shift event is overridden', function (assert) {
		const shift = createShiftRecord(this.store);
		const user = this.store.createRecord('agent', { id: 22 });
		const shiftEventOverride = {
			id: 0,
			overrideFrom: '2024-02-21T00:00:00.000',
			overrideTo: '2024-02-21T00:00:00.000',
			action: 'CREATE',
			user,
		};
		shift.rosters
			.objectAt(0)
			.shiftEventOverrides.pushObject(
				this.store.createRecord('shift-event-override', shiftEventOverride)
			);

		const serializedRecord = serializeRecord(shift, 'edit');

		const expectedSerializedData = {
			rosters: [
				{
					is_only_overridden_events: true,
				},
			],
		};

		assert.equal(
			serializedRecord.rosters[0].is_only_overridden_events,
			expectedSerializedData.rosters[0].is_only_overridden_events,
			'Serialized data matches expected output'
		);
	});

	test('it serializes data correctly when adapterOptions.mode is create', function (assert) {
		const shift = createShiftRecord(this.store);
		shift.rosters
			.objectAt(0)
			.members.pushObject(createMemberRecord(this.store, 17));
		const shiftTime = {
			startTime: '00:00',
			endTime: '12:30',
		};
		shift.rosters.objectAt(0).shiftTimes.pushObject(shiftTime);

		const serializedRecord = serializeRecord(shift, 'create');

		const expectedSerializedData = {
			rosters: [
				{
					members: [
						{
							user: { product_user_id: '17' },
							color_code: '#ffffff',
							roster_type: 'PRIMARY',
						},
					],
				},
			],
		};

		assert.equal(
			serializedRecord.rosters[0].members.length,
			expectedSerializedData.rosters[0].members.length,
			'Serialized data matches expected output'
		);
	});

	test('it normalizes the response appropriately', function (assert) {
		const serializer = this.store.serializerFor('shift');

		const payload = {
			shift: {
				...shift[0],
				id: '53',
				rosters: [
					{
						id: 96,
						roster_type: 'PRIMARY',
						rotation_type: 'DAILY',
						hand_off_day: 'MON',
						hand_off_date: 1,
						custom_rotation_type: 'HOURS',
						custom_rotation_length: 1,
						shift_restriction_type: 'TWENTY4X7',
						members: [
							{
								id: 905,
								user: {
									id: 3,
									name: 'Virat Kohli',
									email: 'virat.kohli@abc.com',
									second_email: null,
									product_user_id: '8',
									phone: '+918999888989',
									mobile: '+9199589111111',
									agent: true,
									group_ids: '1,5,7,8,9,79,80,81',
								},
								roster_type: 'PRIMARY',
								sequence_order: 1,
							},
						],
						shift_times: [],
						shift_events: [],
						shift_event_overrides: [],
					},
				],
			},
		};

		let json = serializer.normalizeResponse(
			this.store,
			this.store.modelFor('shift'),
			payload,
			'53',
			'updateRecord'
		);
		assert.equal(json.data.type, 'shift');
		assert.equal(json.included.length, 3);
		assert.equal(json.included[2].id , payload.shift.rosters[0].members[0].user.product_user_id);

		json = serializer.normalizeResponse(
			this.store,
			this.store.modelFor('shift'),
			payload,
			'53',
			'updateRecord'
		);
		assert.equal(json.data.type, 'shift');
		assert.equal(json.included.length, 3);
	});
});
