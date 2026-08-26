import sinon from "sinon";
import { module, test } from 'qunit';
import { setEventListener, swapElements, checkIfDOMVisibleOnScreen } from 'freshservice/utils/dom-utils';

module('Unit | Utility | dom-utils', function() {
	test('setEventListener() adds event listener to the element', function (assert) {
		const element = document.createElement('div');
		const eventName = 'click';
		const eventHandler = () => {};
		const addEventListenerSpy = sinon.spy(element, 'addEventListener');

		setEventListener(element, eventName, eventHandler);

		assert.ok(addEventListenerSpy.calledOnce, 'addEventListener called once');
		assert.ok(addEventListenerSpy.calledWith(eventName, eventHandler), 'addEventListener called with correct arguments');
	});

	test('swapElements() swaps two elements correctly', function(assert) {
		const parentNode = document.createElement('div');
		const nodeA = document.createElement('div');
		const nodeB = document.createElement('div');
		const siblingA = document.createElement('div');
		parentNode.appendChild(nodeA);
		parentNode.appendChild(siblingA);
		parentNode.appendChild(nodeB);

		assert.equal(nodeA.nextElementSibling, siblingA, 'nodeA => siblingA => nodeB');
		swapElements(nodeA, nodeB);
		assert.equal(nodeB.nextElementSibling, siblingA, 'nodeB => siblingA => nodeA');
  });

	test('checkIfDOMVisibleOnScreen() returns true when element is fully visible', function(assert) {
		const element = document.createElement('div');
    document.body.appendChild(element);
		element.style.position = 'absolute';
		element.style.top = '0';
		element.style.left = '0';
		element.style.width = '100%';
		element.style.height = '100%';

		const isVisible = checkIfDOMVisibleOnScreen(element);

		assert.ok(isVisible, 'Element is fully visible');
		document.body.removeChild(element);
	});

	test('checkIfDOMVisibleOnScreen() returns false when element is not visible', function(assert) {
		const element = document.createElement('div');
    document.body.appendChild(element);
		element.style.position = 'absolute';
		element.style.top = '-1000px';

		const isVisible = checkIfDOMVisibleOnScreen(element);

		assert.notOk(isVisible, 'Element is not visible');
		document.body.removeChild(element);
	});

	test('checkIfDOMVisibleOnScreen() returns true when element is partially visible', function(assert) {
		const element = document.createElement('div');
		document.body.appendChild(element);
		element.style.position = 'absolute';
		element.style.height = '100%';
		element.style.width = '100%';
		element.style.top = '-20%';

		const isVisible = checkIfDOMVisibleOnScreen(element);

		assert.ok(isVisible, 'Element is partially visible');
		document.body.removeChild(element);
	});
});
