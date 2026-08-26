/**
 * Checkout this link to know the reason for implementing this decorator
 * https://confluence.freshworks.com/display/FRES/Ember+-+Extend+for+MSP+decorator
 * 
 * This file provides a decorator function `extendForMSP` that is used to extend or modify properties and methods
 * in classes for MSP (Managed Service Provider) mode. It allows tracking of extended properties and methods
 * and differentiates between parent and child extensions.
 *
 * ### Key Features:
 * - Tracks extended properties and methods in a class.
 * - Differentiates between parent and child extensions using the `extensionType`.
 * - Identifies whether the decorated property is a method or a plain property.
 *
 * ### Exports:
 * - `EXTENSION_TYPE`: An object defining constants for `PARENT` and `CHILD` extension types.
 * - `extendForMSP`: The main decorator function.
 *
 * ### Usage:
 * The `extendForMSP` decorator can be applied to methods or properties in a class to track and differentiate
 * between parent and child extensions.
 *
 * #### Example:
 * ```javascript
 * import extendForMSP, { EXTENSION_TYPE } from 'itildesk/decorators/extend-for-msp';
 *
 * class ParentClass {
 *   @extendForMSP(EXTENSION_TYPE.PARENT)
 *   parentMethod() {
 *     return 'Parent Method';
 *   }
 * }
 *
 * class ChildClass extends ParentClass {
 *   @extendForMSP(EXTENSION_TYPE.CHILD)
 *   childMethod() {
 *     return 'Child Method';
 *   }
 * }
 *
 * console.log(ParentClass.mspExtensions);
 * // Output: [{ propertyType: 'method', propertyKey: 'parentMethod', extensionType: 'parent' }]
 *
 * console.log(ChildClass.mspExtensions);
 * // Output: [{ propertyType: 'method', propertyKey: 'childMethod', extensionType: 'child' }]
 * ```
 */

export const EXTENSION_TYPE = {
	PARENT: 'parent',
	CHILD: 'child',
};

/**
 * Determines whether the given descriptor corresponds to a method or a getter.
 *
 * @param {Object} descriptor - The descriptor of the property being decorated.
 * @returns {boolean} - Returns `true` if the descriptor corresponds to a method or getter, otherwise `false`.
 */
function isMethodDescriptor(descriptor) {
	return (
		descriptor?.get ||
		(descriptor?.value && typeof descriptor.value === 'function')
	);
}

/**
 * A decorator function to extend properties or methods for MSP mode.
 *
 * @param {string} extensionType - The type of extension (`PARENT` or `CHILD`).
 * @returns {Function} - A decorator function that tracks the extended property or method.
 */
export default function extendForMSP(extensionType = EXTENSION_TYPE.PARENT) {
	return function (target, propertyKey, descriptor) {
		// Initialize the `mspExtensions` array on the class constructor if it doesn't exist.
		if (!target.constructor.mspExtensions) {
			target.constructor.mspExtensions = [];
		}

		// Determine the type of the property (method or plain property).
		const propertyType = isMethodDescriptor(descriptor) ? 'method' : 'property';

		// Add the property or method to the `mspExtensions` array with its metadata.
		target.constructor.mspExtensions.push({
			propertyType,
			propertyKey,
			extensionType,
		});

		// Return the descriptor to ensure the decorator doesn't interfere with the original behavior.
		return descriptor || {};
	};
}
