/* eslint-disable no-undef */
/* eslint-disable no-console */
'use strict';
import { Rule, NodeMatcher, recast } from 'ember-template-lint';
import path from 'path';

const { builders: b } = recast;
const { match: nodeMatch } = NodeMatcher;

const RULE_SEVERITY = { OFF: 0, WARNING: 1, ERROR: 2 };

const PAGE_WRAPPER_TAG = 'AppLayout::PageWrapper';
const BEACON_TAG = 'InteractivityBeacon';

// TODO: Doc link pending from @vishnubalajikm about InteractivityBeacon, to be added in warning and error messages.
// eslint-disable-next-line no-unused-vars
const DOC_LINK = "";

const DEFAULT_CONFIG = {
	errorMessage: `'<InteractivityBeacon/>' not found. It is expected to be present when '<AppLayout::PageWrapper>' is used in the file.`,
	warningMessage: `'<InteractivityBeacon/>' not found inside '<AppLayout::PageWrapper>', seems to be misplaced.`,
	allowList: []
};

/**
 * @class CheckInteractivityBeacon
 * @extends Rule
 *
 * @description
 * 	As a general convention, `<InteractivityBeacon />` is expected to be present in main pages that contain `AppLayout::PageWrapper` tag,
 * 	(particularly inside <section.content> tag), for both accurate RUM metrics collection and load deferred legacy assets.
 *
 *	This custom template lint rule will throw :
 *		- ERROR in case beacon is not present when page-wrapper tag is present in the file
 *		- WARNING in case beacon is present else where in the page when page-wrapper tag is present (which is in some files currently)
 *
 *  Has support for adding allow list in the rule configuration (can be boolean or array of allow list), to skip lint checking for those files.
 *
 * @todo
 * 	 - Add documentation link from @vishnubalajikm about InteractivityBeacon in both error and warning.
 *
 * {{!-- GOOD --}}
 * <AppLayout::PageWrapper as |section|>
 * 	...
 * 	<section.content>
 *  	...
 * 		<InteractivityBeacon/>
 *  </section.content>
 *  ...
 * </AppLayout::PageWrapper>
 *
 * {{!-- BAD --}}
 * <AppLayout::PageWrapper as |section|>
 * 	...
 * 	<section.content>
 * 		...
 * 	</section.content>
 *  ...
 * </AppLayout::PageWrapper>
 */
 export default class CheckInteractivityBeacon extends Rule {

	// trackers
	_beaconNodesList = [];
	_pageWrapperNodeList = [];

	// default methods

	parseConfig(config) {
		let configType = typeof config;

    switch (configType) {
      case 'boolean':
				return config ? DEFAULT_CONFIG : false;
			case 'object':
				// eslint-disable-next-line no-case-declarations
				let allowList = Array.isArray(config) ? config : (config && config.allowList ? config.allowList : null);
				return allowList ? { ...DEFAULT_CONFIG, allowList } : false;
      case 'undefined':
        return false;
    }

		let errorMessage = this._createErrorMessage(
			this.ruleName,
			[
				' * boolean - `true` to enable beacon checking / `false` to disable it',
				' * array - An array of allowed file paths, to skip checking',
				' * object - An object with following keys:',
				'    * `allowList` -- An array of allowed file paths, to skip checking',
			],
			config
		);

		throw new Error(errorMessage);
	}

	visitor() {
		return {
			Template: {
				exit: this._process
			},
			ElementNode: {
				enter: this._track
      },
		}
	}

	// private methods

	_createErrorMessage(ruleName, lines, config) {
		return [
			`The ${ruleName} rule accepts one of the following values.`,
			lines,
			`You specified \`${JSON.stringify(config)}\``,
		].join('\n');
	}

	_getContentTag(blockParam) {
		return `${blockParam}.content`;
	}

	get _isFixable() {
		return this._pageWrapperNodeList.length === 1; // since multiple page wrappers case is not fixable without dev intervention
	}

	_isFileAllowed() {
		if (!this.config.allowList)
			return false;

		// Ignoring extensions when comparing, since the allowList must support entries with or without extension.
		const { dir: filePathDir, name: filePathName } = path.parse(this.filePath);
		const currentFilePath = `${filePathDir}/${filePathName}`;
		const allowedPaths = this.config.allowList.map((p) => {
			let { dir, name } = path.parse(p);
			return `${dir}/${name}`;
		});

		return allowedPaths.some(
			(allowedPath) => currentFilePath.indexOf(allowedPath) > -1
		);
	}

	/**
	 * Fix flow - insert the beacon as the last child in the `<section.content> children list ,based on existing indentation setting.
	 */
	_fix() {
		let pageWrapperNode = this._pageWrapperNodeList[0];
		let contentTag = this._getContentTag(pageWrapperNode.blockParams[0]);
		let contentBlock = pageWrapperNode.children.find(n => nodeMatch(n, { type: 'ElementNode', tag: contentTag }));
		let contentBlockChildren = contentBlock.children;
		let lastChildNode = contentBlockChildren[contentBlockChildren.length - 1];
		const NEW_BEACON_NODE = b.element({ name: BEACON_TAG, selfClosing: true }, {});

		if (nodeMatch(lastChildNode, { type: 'TextNode' })) {			 // if last node is text node --> will contain only indentation chars
			const indentationChars = lastChildNode.chars;

			contentBlockChildren.push(
				b.text('\t'),																					 // new text node for new node's indentation fix
				NEW_BEACON_NODE,																			 // new element node for the beacon
				b.text(indentationChars) 															 // new text node with existing indentation setting
			);

		} else { 																									 // </section.content> appears inline to the last html line, so insert beacon at same place
			contentBlockChildren.push(NEW_BEACON_NODE);
		}
	}

	/**
	 * Tracks the page-wrapper node and beacon node presence
	 * @param {Proxy} elementNode
	 * @param {Path} visitorPath
	 */
	_track(elementNode, visitorPath) {

		if (this._isFileAllowed())
			return;

		if (nodeMatch(elementNode, { tag: PAGE_WRAPPER_TAG })) {
			this._pageWrapperNodeList.push(elementNode);
		}

		if (nodeMatch(elementNode, { tag: BEACON_TAG })) {
			this._beaconNodesList.push([elementNode, visitorPath]);
		}
	}

	/**
	 * Processes the tracked values, to determine lint error or warning
	 * @param {Proxy} templateNode
	 */
	_process(templateNode) {

		// Page wrapper present in the file, check for beacon presence ?
		if (this._pageWrapperNodeList.length) {
			const beaconsPresent = this._beaconNodesList.length > 0;

			if (!beaconsPresent) {
				if (this.mode === 'fix') {

					this._isFixable && this._fix();
				} else {

					// Error, if no beacon is found when page-wrapper is present
					this.log({
						isFixable: this._isFixable,
						severity: RULE_SEVERITY.ERROR,
						message: this.config.errorMessage,
						node: templateNode,
					});
				}
			}

			// Warn, if a beacon is not inside a page-wrapper container
			this._beaconNodesList.forEach(([beaconNode, visitorPath]) => {
				let parents = [...visitorPath.parents()];
				let isBeaconInPageWrapper = !!parents.find((n) => n.node.tag === PAGE_WRAPPER_TAG);

				if (!isBeaconInPageWrapper) {
					this.log({
						severity: RULE_SEVERITY.WARNING,
						message: this.config.warningMessage,
						node: beaconNode
					});
				}
			});
		}

		// Page wrapper not present, ignore checking for beacon
	}
};
