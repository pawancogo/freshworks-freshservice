/**
 * -- ADD ALL POLYFILLS HERE --
 * -- please add this prefix (protoOverridden) to methodName, if definition is taken from prototype.js
 *    doing this to avoid overriding legacy's definition, to change when ember is made standalone --
 */

/*
	The polyfill is used to support "Element.cumulativeScrollOffset" in Ember,
	"Element.cumulativeScrollOffset" is used in cases where we have to get
	top and left for an element, irrespective of if that element is scrollable element or not.
	We are overriding "HTMLElement" instead of "Element" as Prototype.js
	has changed the top most parent of Dom Elements to "HTMLElement".
*/
if (!HTMLElement.prototype.protoOverriddenCumulativeScrollOffset) {
	HTMLElement.prototype.protoOverriddenCumulativeScrollOffset = function () {
		var element = this, valueT = 0, valueL = 0;
		do {
			if (element === document.body) {
				var bodyScrollNode = document.documentElement || document.body.parentNode || document.body;
				valueT += !(typeof window.pageYOffset === "undefined") ? window.pageYOffset : bodyScrollNode.scrollTop || 0;
				valueL += !(typeof window.pageXOffset === "undefined") ? window.pageXOffset : bodyScrollNode.scrollLeft || 0;
				break;
			} else {
				valueT += element.scrollTop  || 0;
				valueL += element.scrollLeft || 0;
				element = element.parentNode;
			}
		} while (element);
		return { top: valueT, left: valueL };
	};
}

/*
	This polyfill is used to support "Element.cumulativeOffset" in Ember,
	"Element.cumulativeOffset" is used in cases where we have to get
	top and left for an element relative to top and left of the document.
	We are overriding "HTMLElement" instead of "Element" as Prototype.js
	has changed the top most parent of Dom Elements to "HTMLElement".
*/
if (!HTMLElement.prototype.protoOverriddenCumulativeOffset) {
	HTMLElement.prototype.protoOverriddenCumulativeOffset = function () {
		var element = this;
		var valueT = 0, valueL = 0;
		if (element.parentNode) {
			do {
				valueT += element.offsetTop  || 0;
				valueL += element.offsetLeft || 0;
				element = element.offsetParent;
			} while (element);
		}
		return { top: valueT, left: valueL };
	}
}
