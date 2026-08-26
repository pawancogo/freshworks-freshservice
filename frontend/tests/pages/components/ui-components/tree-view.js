import { create, collection, isVisible, clickable, count, attribute, hasClass } from 'ember-cli-page-object';

const SELECTORS = {
	treeNode: '[data-test-id=tree-node]',
	nodeLabel: '.node-label',
	nodeToggleBtn: '[data-test-id=node-toggle-btn]',
	treeNodeChildElements: '.tree-node-wrapper [data-test-id=tree-node]'
};

export default create({
	treeNode: collection(SELECTORS.treeNode, {
		isNodeExpanded: attribute('aria-expanded'),
		level: attribute('aria-level'),
		isNodeActive: hasClass('active', SELECTORS.nodeLabel),
		toggle: clickable(SELECTORS.nodeToggleBtn),
		clickNode: clickable(SELECTORS.nodeLabel),
		children: {
			count: count(SELECTORS.treeNodeChildElements),
			isVisible: isVisible(SELECTORS.treeNodeChildElements)
		},
	})
});
