import Trigger from 'ember-basic-dropdown/components/basic-dropdown/trigger';
import classic from 'ember-classic-decorator';

/**
	Overriding the BasicDropdown trigger component inside the addon to add and remove event listeners properly during initialisation and component destruction
*/

@classic
export default class extends Trigger {
	constructor() {
		super(...arguments);
		// aria-expanded is removed for certain power select types so use data-expanded if aria-expanded is not available
		this.attributeBindings = [...this.attributeBindings, 'data-expanded', 'aria-required']
		this.touchStartHandler = this.touchStartHandler.bind(this);
		this.touchEndHandler = this.touchEndHandler.bind(this);
		this.mouseDownHandler = this.mouseDownHandler.bind(this);
		this.clickHandler = this.clickHandler.bind(this);
		this.keyDownHandler = this.keyDownHandler.bind(this);
		this.optionalHandlersEventCallback = this.optionalHandlersEventCallback.bind(this);
	}

	touchStartHandler() {
		document.addEventListener('touchmove', this._touchMoveHandler);
	}

	touchEndHandler(e) {
		this.send('handleTouchEnd', e);
	}

	mouseDownHandler(e) {
		this.send('handleMouseDown', e);
	}

	keyDownHandler(e) {
		if (this.allowSpaceInKBInput && e.keyCode === 32) {
			return;
		}
		this.send('handleKeyDown', e);
	}

	clickHandler(e) {
		if (!this.isDestroyed) {
			this.send('handleClick', e);
		}
	}

	optionalHandlersEventCallback(event) {
		const type = event.type;
		let customEventHandlerName;
		switch (type) {
			case 'mouseenter':
				customEventHandlerName = 'onMouseEnter';
				break;
			case 'mouseleave':
				customEventHandlerName = 'onMouseLeave';
				break;
			case 'focus':
				customEventHandlerName = 'onFocus';
				break;
			case 'blur':
				customEventHandlerName = 'onBlur';
				break;
			case 'focusin':
				customEventHandlerName = 'onFocusIn';
				break;
			case 'focusout':
				customEventHandlerName = 'onFocusOut';
				break;
			case 'keyup':
				customEventHandlerName = 'onKeyUp';
				break;
		}
		if (customEventHandlerName) {
			const eventCallback = this[customEventHandlerName];
			eventCallback(this.dropdown, event);
		}
	}

	addMandatoryHandlers() {
		// This is overridden here and do not call super method as it will again add the same listeners again and those wont be removed when component is destroyed

		this.addOrRemoveMandatoryHandlers(true);
	}

	addOptionalHandlers() {
		// This is overridden here and do not call super method as it will again add the same listeners again and those wont be removed when component is destroyed

		this.addOrRemoveOptionalHandlers(true);
	}

	addOrRemoveMandatoryHandlers(canAttach) {
		let eventListenerMethodName = canAttach ? 'addEventListener' : 'removeEventListener';
		if (this.isTouchDevice) {
			// If the component opens on click there is no need of any of this, as the device will
			// take care tell apart faux clicks from scrolls.
			this.element[eventListenerMethodName]('touchstart', this.touchStartHandler);
			this.element[eventListenerMethodName]('touchend', this.touchEndHandler);
		}
		this.element[eventListenerMethodName]('mousedown', this.mouseDownHandler);
		this.element[eventListenerMethodName]('click', this.clickHandler);
		this.element[eventListenerMethodName]('keydown', this.keyDownHandler);
	}

	addOrRemoveOptionalHandlers(canAttach) {
		let eventListenerMethodName = canAttach ? 'addEventListener' : 'removeEventListener';
		if (this.onMouseEnter) {
			this.element[eventListenerMethodName]('mouseenter', this.optionalHandlersEventCallback);
		}
		if (this.onMouseLeave) {
			this.element[eventListenerMethodName]('mouseleave', this.optionalHandlersEventCallback);
		}
		if (this.onFocus) {
			this.element[eventListenerMethodName]('focus', this.optionalHandlersEventCallback);
		}
		if (this.onBlur) {
			this.element[eventListenerMethodName]('blur', this.optionalHandlersEventCallback);
		}
		if (this.onFocusIn) {
			this.element[eventListenerMethodName]('focusin', this.optionalHandlersEventCallback);
		}
		if (this.onFocusOut) {
			this.element[eventListenerMethodName]('focusout', this.optionalHandlersEventCallback);
		}
		if (this.onKeyUp) {
			this.element[eventListenerMethodName]('keyup', this.optionalHandlersEventCallback);
		}
	}

	willDestroyElement() {
		super.willDestroyElement();

		this.addOrRemoveMandatoryHandlers(false);
		this.addOrRemoveOptionalHandlers(false);
	}
}
