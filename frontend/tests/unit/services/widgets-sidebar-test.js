import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { addListener, removeListener } from '@ember/object/events';
import sinon from 'sinon';
import { REQ_INFO, SUMMARY, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';

module('Unit | Service | widgets-sidebar', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.service = this.owner.lookup('service:widgets-sidebar');
	});

	test('triggerWidgetIcon for default REQ_INFO widget sends reqInfoWidgetTrigger and does not scroll', function (assert) {
		assert.expect(2);

		const target = {
			onReqInfo() {
				assert.ok(true, 'reqInfoWidgetTrigger listener invoked');
			},
		};
		const scrollStub = sinon.stub(this.service, 'scrollToWidget');

		addListener(this.service, 'reqInfoWidgetTrigger', target, 'onReqInfo');

		this.service.triggerWidgetIcon({
			id: REQ_INFO,
			widgetId: WIDGET_ID_BY_NAME[REQ_INFO],
		});

		removeListener(this.service, 'reqInfoWidgetTrigger', target, 'onReqInfo');
		scrollStub.restore();

		assert.ok(scrollStub.notCalled, 'scrollToWidget is not used for default requester info');
	});

	test('triggerWidgetIcon for default non-REQ_INFO widget calls scrollToWidget with widgetId and isAccordion', function (assert) {
		const scrollStub = sinon.stub(this.service, 'scrollToWidget');

		this.service.triggerWidgetIcon({
			id: SUMMARY,
			widgetId: WIDGET_ID_BY_NAME[SUMMARY],
			isAccordion: false,
		});

		assert.ok(
			scrollStub.calledOnceWithExactly(WIDGET_ID_BY_NAME[SUMMARY], false),
			'scrollToWidget receives container id and accordion flag',
		);
		scrollStub.restore();
	});

	test('triggerWidgetIcon for marketplace widget calls scrollToWidget with MkpWidget id', function (assert) {
		const scrollStub = sinon.stub(this.service, 'scrollToWidget');

		this.service.triggerWidgetIcon({
			id: 999001,
			widgetId: 'ignored-for-mkp',
			mkpApp: true,
		});

		assert.ok(scrollStub.calledOnceWithExactly('999001MkpWidget', true), 'mkp widgets use idMkpWidget container id');
		scrollStub.restore();
	});

	test('triggerWidgetIcon for installed native app without parent scrolls to widgetId', function (assert) {
		this.service.applicationWidgets = ['harvest'];

		const scrollStub = sinon.stub(this.service, 'scrollToWidget');

		this.service.triggerWidgetIcon({
			id: 'harvest',
			widgetId: 'some-harvest-widget-id',
			mkpApp: false,
		});

		assert.ok(scrollStub.calledOnceWithExactly('some-harvest-widget-id', true), 'native app scroll uses widgetId');
		scrollStub.restore();
	});

	test('triggerWidgetIcon for native app with parentWidgetId sends parent trigger event', function (assert) {
		assert.expect(2);

		const target = {
			// sendEvent applies `params` with method.apply(target, params), so the child id is the first arg (not sender).
			onParentTrigger(appId) {
				assert.strictEqual(appId, 'office365', 'child app id is passed to parent trigger');
			},
		};
		const scrollStub = sinon.stub(this.service, 'scrollToWidget');

		this.service.applicationWidgets = ['office365'];

		addListener(this.service, 'reqInfoWidgetTrigger', target, 'onParentTrigger');

		this.service.triggerWidgetIcon({
			id: 'office365',
			widgetId: WIDGET_ID_BY_NAME[REQ_INFO],
			parentWidgetId: REQ_INFO,
			mkpApp: false,
		});

		removeListener(this.service, 'reqInfoWidgetTrigger', target, 'onParentTrigger');
		scrollStub.restore();

		assert.ok(scrollStub.notCalled, 'scroll is skipped when parentWidgetId is set');
	});
});
