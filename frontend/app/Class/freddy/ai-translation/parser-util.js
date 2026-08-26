import recast from 'ember-template-recast';

/**
 * @class FreddyTranslationParserUtil
 * @author [Prabakaran Raja](@prabakaranfresh)
 * @description This FreddyTranslationParserUtil class is responsible for parsing HTML content and extracting text nodes.
 * And provide a new HTML Content updating the text with the new translated content.
 * It uses the ember-template-recast to parse the HTML to AST, update the new text in the tree and print it back to HTML.
 */

const DOM_PARSE_SWITCH_THRESHOLD_ELEMENTS_COUNT = 500;
export default class FreddyTranslationParserUtil {
	isParseFailure = false;
	isDOMParse = false;

	log = window?.localStorage?.getItem('debug_ui') ? console.log : () => {};
	logFormat = 'color:#d06500;font-weight:bold;background:#00000060';


	constructor({ isRichText = false, isRTL = false }) {
		this.elMapping = {};
		this.parsedContent = {};
		this.isRichText = isRichText;
		this.isRTL = isRTL;
		this.domEl = null;
	}

	/**
	 * @public
	 * @param {HTMLElement | String} el
	 * @description This method is the entry point from component for extracting the text nodes from the given HTML element.
	*/
	getTranslateArray(el) {
		return this.isRichText ? this.parseEl(el) : [el.textContent.trim()];
	}

	parseEl(el) {
		const content = (el instanceof HTMLElement) ? el.innerHTML : el;

		if(content.split('</').length > DOM_PARSE_SWITCH_THRESHOLD_ELEMENTS_COUNT) {
			this.log('%c🤖 Possible render blocking content identified by Translation Parser. Switching to DOM Tree parse instead of AST parse', this.logFormat);
			this.isDOMParse = true;
			return this.domParse(content);
		}
		else {
			return this.recastParse(content);
		}
	}

	/**
	 * @private
	 * @param {HTMLElement | String} el
	 * @description This method is responsible for parsing the HTML content using recast parser.
	 *
	 * @important
	 * NOTE: Option to pass the html element and the user entered Froala HTML content directly to the recast parser is viable
	 *
	 * FIXME: The recast.parse is render blocking if the html content too long (More than 25k characters). This has to be handled.
	 * Possible Solution: Move this to a web worker or use a different parser directly from DOM.
	*/
	recastParse(content) {
		try {
			this.parsedContent = recast.parse(content);

			this.elMapping = this._addTextNodeContent(this.parsedContent.body, []);
			return this.elMapping.map(elContent => elContent.text);
		}
		catch (e) {
			console.error('Error in parsing the content', e);
			this.isParseFailure = true;
			return [content];
		}
	}

	/**
	 * @private
	 * @param {Array} nodes
	 * @param {Array} elMapping
	 * @description This is a recursive method responsible for extracting the text nodes from the given nodes.
	 * The initial nodes will be the AST body nodes from the recast parser.
	 */
	_addTextNodeContent(nodes, elMapping) {
		nodes.forEach((node) => {
			if (node.type === 'TextNode' && node.chars.trim().length > 0) {
				elMapping.push({
					text: node.chars,
					el: node
				});
			}
			node.children?.length && this._addTextNodeContent(node.children, elMapping);
		});
		return elMapping;
	}

	/**
	 * @public
	 * @param {Array} translatedContent
	 * @description This method is responsible for updating the new translated content in the HTML tree.
	 * It uses the elMapping to update the text nodes with the new translated content.
	 * And once the new HTML string is generated, it clears the elMapping and parsedContent to free up the tree memory,
	 * as the AST tree occupies significant memory in the browser and is not needed anymore
	 */
	updatedContent(translatedContent) {
		if(!this.isRichText) {
			return translatedContent[0];
		}

		if(this.isParseFailure) {
			this.log('%c🤖 return direct content due to parse failure' + translatedContent, this.logFormat);
			this.reset();
			return translatedContent[0];
		}

		const updatedContent = this.isDOMParse ? this.getContentFromDOM(translatedContent) : this.getContentFromAST(translatedContent);
		const htmlString = this._updateRTLDirection(updatedContent);

		this.reset();

		return htmlString;
	}

	reset() {
		this.elMapping = null;
		this.parsedContent = null;
		this.elMapping = {};
		this.parsedContent = {};
		this.domEl = null;
	}

	getContentFromAST(translatedContent) {
		this.elMapping.forEach((elContent, index) => {
			// Guard: when API returns fewer segments than nodes (e.g. translator merged boundaries), avoid undefined
			elContent.el.chars = translatedContent[index] ?? '';
		});

		return recast.print(this.parsedContent);
	}

	// DOM Parsing methods
	domParse(content) {
		this.domEl = document.createElement('div');
		this.domEl.innerHTML = content;
		const elMapping = [];
		this._recAddText(this.domEl, elMapping);

		this.elMapping = elMapping;
		return this.elMapping.map((elContent) => {return elContent.nodeValue });
	}

	_recAddText(node, elMapping) {
		node.childNodes.forEach((child) => {
			if (child.nodeType === Node.TEXT_NODE && child.nodeValue.trim() !== '') {
				this._processNodeAndAddText(child, elMapping);
			} else {
				this._recAddText(child, elMapping);
			}
		});
	}

	_processNodeAndAddText(node, elMapping) {
		const parent = node.parentNode;
		this._isAllowedToTranslate(parent) && elMapping.push(node)
	}

	_isAllowedToTranslate(el) {
		return !(el.tagName === 'A' && el.getAttribute('href') === el.innerText.trim());
	}

	getContentFromDOM(translatedContent) {
		this.elMapping.forEach((elContent, index) => {
			// Guard: when API returns fewer segments than nodes (e.g. translator merged boundaries), avoid undefined
			elContent.nodeValue = translatedContent[index] ?? '';
		});
		return this.domEl.innerHTML;
	}

	_updateRTLDirection(content) {
		// Since we are updating the html string directly, there might be cases where the direction is set to rtl in the original content.
		// Yet the possibility of that is considered to be very negligible and hence not handled owing to the performance impact.
		return this.isRTL ? `<div dir="rtl">${content.replace(/dir="ltr"/g, '')}</div>` : content.replace(/dir="rtl"/g, '');
	}

}
