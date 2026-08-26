/**
 * This util helper serves to make an element resizable when absolutely positioned with respect to
 * a parent container.
 * @selector - @string - The selector string of the element to be resized
 * @stopResizeCallback - @function - This is the callaback function called on stop of resizing
 *
 * This helper method returns the element along with the computed height and width of the element.
 *
 * Reference: https://medium.com/the-z/making-a-resizable-div-in-js-is-not-easy-as-you-think-bda19a1bc53d
 */
const makeElementResizable = function(selector, stopResizeCallback) {
	const element = document.querySelector(selector);
	const resizers = document.querySelectorAll(selector + ' .resizer');
	const minimum_height = 20;
	const minimum_width = 100;
	let original_width = 0;
	let original_height = 0;

	let computedOffsetX, computedOffsetY = 0;
	let style = window.getComputedStyle(element, null);
	let leftOffset;
	let topOffset;
	let width, height;

	for (let i = 0;i < resizers.length; i++) {
		const currentResizer = resizers[i];
		currentResizer.addEventListener('mousedown', function(e) {
			e.preventDefault();
			original_width = parseFloat(getComputedStyle(element, null).getPropertyValue('width').replace('px', ''));
			original_height = parseFloat(getComputedStyle(element, null).getPropertyValue('height').replace('px', ''));

			leftOffset = parseInt(style.getPropertyValue("left"), 10)
			topOffset = parseInt(style.getPropertyValue("top"), 10);

			window.addEventListener('mousemove', resize);
			window.addEventListener('mouseup', stopResize);
		})

		let resize = function(e) {
			let rect = element.parentElement.getBoundingClientRect();
			element.classList.add('resizing');
			computedOffsetX = Math.floor(e.clientX - rect.left);
			computedOffsetY = Math.floor(e.clientY - rect.top);

			if (currentResizer.classList.contains('bottom-right')) {
				width = Math.abs(computedOffsetX - leftOffset);
				height = Math.abs(computedOffsetY - topOffset);
			}
			else if (currentResizer.classList.contains('bottom-left')) {
				width = Math.abs(original_width + (leftOffset - computedOffsetX));
				height = Math.abs(computedOffsetY - topOffset);

				if (width > minimum_width) {
					element.style.left = (computedOffsetX) + 'px';
				}
			}
			else if (currentResizer.classList.contains('top-right')) {
				width = Math.abs(computedOffsetX - leftOffset);
				height = Math.abs(original_height + topOffset - computedOffsetY);

				if (height > minimum_height) {
					element.style.top = (computedOffsetY) + 'px';
				}
			}
			else { // Top left
				width = Math.abs(original_width + (leftOffset - computedOffsetX));
				height = Math.abs(original_height + topOffset - computedOffsetY);

				if (width > minimum_width) {
					element.style.left = (computedOffsetX) + 'px';
				}
				if (height > minimum_height) {
					element.style.top = (computedOffsetY) + 'px';
				}
			}

			if (width > minimum_width) {
				element.style.width = width + 'px'
			}
			if (height > minimum_height) {
				element.style.height = height + 'px'
			}
		}

		let stopResize = function() {
			window.removeEventListener('mousemove', resize);
			window.removeEventListener('mouseup', stopResize);
			element.classList.remove('resizing');
			stopResizeCallback && stopResizeCallback(element, { height, width });
		}
	}
}

export default makeElementResizable;
