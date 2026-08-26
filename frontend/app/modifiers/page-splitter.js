import Modifier from 'ember-modifier';
import { inject as service } from '@ember/service';
import { debounce } from "@ember/runloop";

const A4HeightPx = 1056;

/**
 *	If we put this modifier for an element, based on the height of the child element,
 *	Will split the heights based on the A4 page height and show with the line and
 *	corresponding page number associate to the given element.
 * 
 *	Sample Usage:
 *		<div class="container-to-add-splitter" {{page-splitter content=this.content}}>
 *			<div class="container"></div>
 *		</div>
 */
export default class PageSplitterModifier extends Modifier {
	existingNumberOfLines = 0;

	@service intl;

	get disabled() {
		return this.args.named?.disabled || false;
	}

	/**
	 * Will create the lines based on the height of the child element
	 * and name the page numbers for each lines.
	 * @param {Object} wrapper 
	 * @param {Number} numberOfLines 
	 */
	createPageSplitters(wrapper, numberOfLines, additionalHeight) {
		let start = this.existingNumberOfLines;
		let fragment = document.createDocumentFragment(); // Using document fragments for minimizing reflows and repaint

		while (start < numberOfLines) {
			let lineElement = document.createElement('div');
			let nameElement = document.createElement('div');

			let currentPageHeight = (start + 1) * A4HeightPx;

			lineElement.style.top = `${currentPageHeight + additionalHeight}px`;

			lineElement.classList.add('page-splitter');
			nameElement.classList.add('page-split-name');

			nameElement.innerText = this.intl.t('fs.common.page_number', { number: (start + 1) });

			lineElement.appendChild(nameElement);
			fragment.appendChild(lineElement);

			start++;
		}
		wrapper.appendChild(fragment);
		this.existingNumberOfLines = numberOfLines;
	}

	/**
	 * Remove all the page splitter elements whenever there is a change in the height
	 * of the child element
	 */
	removePageSplitters(numberOfLines) {
		document.querySelectorAll('.page-splitter')?.forEach((element, index) => {
			if((index + 1) > numberOfLines) {
				element.remove();
			}
		});
		this.existingNumberOfLines = numberOfLines;
	}

	/**
	 * Will check the numberOfLines is different than the the previous iteration.
	 * If so will remove the existing page lines and add new one based on the height.
	 */
	processContent() {
		const childElement = document.querySelector(this.args.named?.childSelector) || this.element.children?.[0];
		const childHeight = childElement.clientHeight;

		const elementTop = this.element.getBoundingClientRect().top;
		const childTop = childElement.getBoundingClientRect().top;

		const style = window.getComputedStyle(childElement);
		const paddingBottom = parseFloat(style.paddingBottom);

		// additionalHeight is extra height associated with parent to child element and removing the padding of child to draw the lines.
		const additionalHeight = Math.abs(childTop - elementTop) - paddingBottom;

		const numberOfLines = Math.floor(childHeight / A4HeightPx);

		if (this.existingNumberOfLines < numberOfLines) {
			this.createPageSplitters(this.element, numberOfLines, additionalHeight);
			this.args.named.onPageLinesChange?.(numberOfLines);
		}
		else if (this.existingNumberOfLines > numberOfLines) {
			this.removePageSplitters(numberOfLines);
			this.args.named.onPageLinesChange?.(numberOfLines);
		}
	}

	/**
	 * Will call the page splitter method if there is any change in the content which is passed
	 */
	didUpdateArguments() {
		if(!this.disabled) {
			debounce(this, this.processContent, 1000);
		}
	}

	/**
	 * Will call initially when the modifier is added to the element
	 */
	didInstall() {
		if(!this.disabled) {
			debounce(this, this.processContent, 1000);
		}
	}
}
