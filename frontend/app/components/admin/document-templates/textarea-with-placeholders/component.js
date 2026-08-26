import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { next } from '@ember/runloop';
import { debounce } from '@ember/runloop';
import { isEmpty } from '@ember/utils';

export default class TextareaWithPlaceholdersComponent extends Component {
	@reads('args.placeholdersConfig') placeholdersConfig;
	@reads('args.allPlaceholders') allPlaceholders;
	@reads('args.searchPlaceholdersLimit') searchPlaceholdersLimit; // all placeholders if undefined

	@tracked value = '';
	@tracked showDropdown = false;
	@tracked filteredOptions = [];
	@tracked activeIndex = 0;

	wrapperRef = null;
	textareaEl = null;
	prefixEl = null;

	get placeholderModules() {
		return Object.keys(this.placeholdersConfig || {});
	}

	get enablePlaceholders() {
		return !isEmpty(this.allPlaceholders);
	}

	_filterOptions(cursorPos) {
		const beforeCursor = this.value.slice(0, cursorPos);

		// Match `{{` + optional word characters before the cursor
		const match = beforeCursor.match(/{{([^}]*)$/);
		if (match && !match[1].startsWith('{')) {
			const searchTerm = match[1].toLowerCase();
			const results = [];
			for (const option of this.allPlaceholders) {
				if (this.searchPlaceholdersLimit && results.length >= this.searchPlaceholdersLimit) break; // Limit to searchPlaceholdersLimit results. Search all if undefined
				const searchable = option.value;
				if (searchable.toLowerCase().includes(searchTerm)) {
					results.push({
						...option,
						highlightedValue: option.value.replace(
							searchTerm,
							`<span>${searchTerm}</span>`
						),
					});
				}
			}
			this.filteredOptions = results;
			this.showDropdown = this.filteredOptions.length > 0;
			this.activeIndex = 0; // reset highlight
			this.scrollActiveOptionIntoView();
		} else {
			this.showDropdown = false;
		}
	}

	@action registerWrapper(el) {
		this.wrapperRef = el;
	}

	@action scrollActiveOptionIntoView() {
		next(() => {
			document.querySelector('.placeholder-textarea-dropdown li.active')?.scrollIntoView({ block: 'nearest' });
		});
	}

	@action
	onChange(value) {
		this.value = value;
		this.args.onChange?.(this.value);
	}

	@action
	handleInput(event) {
		this.onChange(event.target.value);
		if (this.allPlaceholders?.length > 0) {
			debounce(this, this._filterOptions, event.target.selectionStart, 300);
		}
	}

	@action
	handleKeydown(event) {
		const { key } = event;

		// Prevent new line on Enter
		if (key === 'Enter') {
			event.preventDefault();
		}

		// Stop if dropdown is not visible
		if (!this.showDropdown) return;

		const moveIndex = (delta) => {
			this.activeIndex = (this.activeIndex + delta + this.filteredOptions.length) % this.filteredOptions.length;
			this.scrollActiveOptionIntoView();
		};

		switch (key) {
			case 'ArrowDown':
				event.preventDefault();
				moveIndex(1);
				break;

			case 'ArrowUp':
				event.preventDefault();
				moveIndex(-1);
				break;

			case 'Enter':
			case 'Tab':
				event.preventDefault();
				this.insertOption(this.filteredOptions[this.activeIndex]);
				break;

			case 'Escape':
				this.showDropdown = false;
				break;
		}
	}

	@action
	handleFocusOut(event) {
		// If focus moved outside the wrapper → close dropdown
		if (!this.wrapperRef.contains(event.relatedTarget)) {
			if (event.target === this.textareaEl) {
				this.onChange(event.target.value);
				this.args.onBlur?.();
			}
			this.showDropdown = false;
		}
	}

	@action
	insertOption(option) {
		let cursorPos = this.textareaEl.selectionStart;
		let beforeCursor = this.value.slice(0, cursorPos);
		let afterCursor = this.value.slice(cursorPos);

		// Replace last `{{...` fragment before cursor with selected option
		beforeCursor = beforeCursor.replace(/{{[^}]*$/, '') + option.value;

		this.value = beforeCursor + afterCursor;

		// Update cursor position after inserted option
		this.textareaEl.value = this.value;
		this.textareaEl.focus();
		this.textareaEl.selectionStart = this.textareaEl.selectionEnd = beforeCursor.length;

		this.showDropdown = false;

		this.args.onChange?.(this.value);
	}

	@action
	syncScroll(event) {
		if (this.prefixEl) {
			// Sync vertical scroll of prefix element with textarea content
			this.prefixEl.style.transform = `translateY(-${event.target.scrollTop}px)`;
		}
	}

	@action
	onMountTextarea(element) {
		this.textareaEl = element.querySelector('#placeholder-textarea');
		if (this.args.prefix) {
			this.prefixEl = element.querySelector('.placeholder-textarea-prefix');
			const range = document.createRange();
			range.selectNodeContents(this.prefixEl);

			const lineRects = range.getClientRects();
			const isRTL = window.getComputedStyle(this.prefixEl).direction === 'rtl';

			let visualLineCount, lastLineTotalWidth;

			if (isRTL) {
				// For RTL with BiDi text: group rects by top position to find actual visual lines
				const visualLines = [];
				let currentTop = null;
				let currentLine = [];

				for (const rect of lineRects) {
					if (rect.top !== currentTop) {
						if (currentLine.length > 0) {
							visualLines.push(currentLine);
						}
						currentLine = [rect];
						currentTop = rect.top;
					} else {
						currentLine.push(rect);
					}
				}
				if (currentLine.length > 0) {
					visualLines.push(currentLine);
				}

				visualLineCount = visualLines.length;
				// Sum all rect widths on the last visual line
				lastLineTotalWidth = visualLines[visualLineCount - 1].reduce((sum, rect) => sum + rect.width, 0);
			} else {
				// For LTR: simple approach works fine
				visualLineCount = lineRects.length;
				lastLineTotalWidth = lineRects[lineRects.length - 1].width;
			}

			// Apply vertical padding for wrapped lines
			const extraLines = visualLineCount - 1;
			this.textareaEl.style.paddingTop = `calc(var(--spacing-100) + ${extraLines * 20}px)`;

			// Apply horizontal indent (works for both LTR and RTL)
			this.textareaEl.style.textIndent = `${lastLineTotalWidth}px`;
		}
		this.updateValue();
	}

	@action updateValue() {
		if (this.args.value !== this.value) {
			this.value = this.args.value;
		}
	}
}
