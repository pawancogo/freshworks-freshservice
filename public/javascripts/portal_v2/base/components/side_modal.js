/** @type { SideModalActions } */
var SideModal = null;

/*

  options:
    temaplate (function)             : Compiled HBS template to be rendered inside the sidemodal
    data (Object)                    : Data to be provided to the template
    initialFocus (String | String[]) : Element ID to set focus. If array of ID's passed,
                                       sets focus on first found element
    skipCloseCheck (Boolean)         : to skip the checkClose Function callback; to stay in the current state

  event listener functions:
    afterClose (closeOptions) => {}  : Function to be called after closing the sidemodal
  =====================================================
  Sample usage:
  -------------

  new SideModalActions({
    trigger: <HTMLElement> which triggered the side modal (Used to bring back focus on close),
    data: {},
    afterClose: function(options) {
      // Do something
    },
    skipCloseCheck: true
  });
*/
function SideModalActions(options) {
	if (SideModal) {
		SideModal.updateSideModal(options);
		return SideModal;
	}
	SideModal = this;
	this.options = options;
	this.events = {
		KEYDOWN: 'keydown',
		FOCUS: 'focus'
	};
	this.initSideModal();
}

SideModalActions.prototype = {
	constructor: SideModalActions,

	initSideModal: function () {
		var wormholeEl = document.getElementById('wormhole');
		wormholeEl.innerHTML = COMPONENT_TEMPLATES.side_modal();
		wormholeEl.setAttribute('aria-hidden', false);
		var sideModalBody = document.getElementById('side-modal-body');
		if (this.options.template) {
			sideModalBody.innerHTML = this.options.template(this.options.data);
		}
		else {
			sideModalBody.innerHTML = '';
		}
		wormholeEl.style.display = '';
		this.modal = document.getElementById('side-modal-content');
		this.modal.classList.add('open');
		this.modal.classList.toggle(this.options.customClassName, this.options.customClassName);
		SideModal.bodyScrollDisable();
		this.onOpen();
	},

	updateSideModal: function (data) {
        data.trigger = this.options.trigger;
        data.afterClose = this.options.afterClose;
		this.options = data;
		var sideModalBody = document.getElementById('side-modal-body');
		if (this.options.template) {
			sideModalBody.innerHTML = this.options.template(this.options.data);
		}
		else {
			sideModalBody.innerHTML = '';
		}
		this.onRender();
	},

	onOpen: function () {
		SideModal.attachEventsOnOpen();
		SideModal.onRender();
		/*
			onOpen is called synchronously before even completing SideModalActions call.
			So there is no way to attach event listener on SideModal.modal element.
			Hence triggering it on document object. The same goes for all custom events in SideModal
		*/
		triggerFSEvent({
			event: FSEVENTS.SIDEMODALOPEN,
			element: document
		});
	},

	onRender: function () {
		var initialFocusId = this.options.initialFocus;
		if (initialFocusId) {
			if (initialFocusId instanceof Array) {
				for (var i = 0; i < initialFocusId.length; ++i) {
					var el = document.getElementById(initialFocusId[i]);
					if (el) {
						el.focus();
						break;
					}
				}
			}
			else {
				document.getElementById(initialFocusId).focus();
			}
		}
		/** @type { HTMLElement } */
		triggerFSEvent({
			event: FSEVENTS.SIDEMODALRENDERED,
			element: document
		});
	},

	bodyScrollDisable: function () {
		document.body.classList.add('side-modal-open');
	},

	bodyScrollEnable: function () {
		document.body.classList.remove('side-modal-open');
	},

	attachEventsOnOpen: function () {
		var closeBtn = document.getElementById('side-modal-close');
		var sideModalArea = document.getElementById('side-modal');
		closeBtn.addEventListener('click', SideModal.close, true);
		if (!this.options.skipCloseCheck) {
			sideModalArea.addEventListener('click', SideModal.checkClose, true);
		}
		document.addEventListener(SideModal.events.KEYDOWN, SideModal.keyEvents, true);
		document.addEventListener(SideModal.events.FOCUS, SideModal.focusUtil.trapFocus, true);
	},

	focusUtil: {
		ignoreTrapFocus: false,

		isFocusable: function (element) {
			if (element.tabIndex > 0 ||
					(element.tabIndex === 0 && element.getAttribute('tabIndex') !== null)) {
				return true;
			}
			if (element.disabled) {
				return false;
			}
			switch (element.nodeName) {
				case 'A':
					return !!element.href && element.rel != 'ignore';
				case 'INPUT':
					return element.type != 'hidden' && element.type != 'file';
				case 'BUTTON':
				case 'SELECT':
				case 'TEXTAREA':
					return true;
				default:
					return false;
			}
		},

		attemptFocus: function (element) {
			if (!SideModal.focusUtil.isFocusable(element)) {
				return false;
			}
			SideModal.focusUtil.ignoreTrapFocus = true;
			try {
				element.focus();
				SideModal.focusUtil.lastFocus = element;
			}
			catch (ex) {}
			SideModal.focusUtil.ignoreTrapFocus = false;
			return document.activeElement === element;
		},

		focusLastDescendant: function (element) {
			var childNodes = element.childNodes;
			for (var i = childNodes.length - 1; i >= 0; --i) {
				var child = childNodes[i];
				if (SideModal.focusUtil.attemptFocus(child) ||
						SideModal.focusUtil.focusLastDescendant(child)) {
					return true;
				}
			}
			return false;
		},

		trapFocus: function (event) {
			if (SideModal.focusUtil.ignoreTrapFocus) {
				return;
			}
			var targetEl = event.target;
			if (SideModal.modal.contains(targetEl)) {
				SideModal.focusUtil.lastFocus = targetEl;
			}
			else {
				var closeBtn = document.getElementById('side-modal-close');
				if (SideModal.focusUtil.lastFocus !== closeBtn) {
					SideModal.focusUtil.ignoreTrapFocus = true;
					SideModal.focusUtil.lastFocus = closeBtn;
					closeBtn.focus();
					SideModal.focusUtil.ignoreTrapFocus = false;
				}
				else {
					SideModal.focusUtil.focusLastDescendant(SideModal.modal);
				}
			}
		}
	},

	detachEventsOnClose: function () {
		document.removeEventListener(SideModal.events.KEYDOWN, SideModal.keyEvents, true);
		document.removeEventListener(SideModal.events.FOCUS, SideModal.focusUtil.trapFocus, true);
	},

	keyEvents: function (event) {
		switch (event.keyCode) {
			case 27:
				event.stopPropagation();
				SideModal.close();
				break;
		}
	},

	checkClose: function(event) {
		var element = event.target;
		while(element) {
			if(element.id && element.id == 'side-modal-content') {
				return false;
			}
			element = element.parentElement;
		}
		SideModal.close();
	},

	close: function (event, opts) {
		triggerFSEvent({
			event: FSEVENTS.SIDEMODALCLOSED,
			element: document
		});
		SideModal.detachEventsOnClose();
		SideModal.modal.classList.remove('open');
		var wormholeEl = document.getElementById('wormhole');
		wormholeEl.setAttribute('aria-hidden', true);
		SideModal.bodyScrollEnable();
		var triggerEl = SideModal.options.trigger;
		if (triggerEl) {
			triggerEl.focus();
        }
        var afterClose = SideModal.options.afterClose;
        SideModal = null;
        if (afterClose) {
			afterClose(opts);
		}
		SideModal = null;
		setTimeout(function() {
			wormholeEl.style.display = 'none';
		}, 300);
	}
};
