import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import treeViewPage from 'freshservice/tests/pages/components/ui-components/tree-view';

const renderComponent = async (thisRef, sinon, props = {}) => {
	thisRef.setProperties({
		selectedNodeId: null,
		onNodeClick: sinon.spy(),
		displayHierarchicalView: true,
		data: thisRef.server.db.assetTypes.map(rec => {
			rec.id = +rec.id;
			return rec;
		}),
		...props
	});

	await render(hbs`
		<UiComponents::TreeView
			@onNodeClick			=	{{this.onNodeClick}}
			@isLoading				=	{{this.isLoading}}
			@selectedNodeId			=	{{this.selectedNodeId}}
			@treeData				=	{{this._treeData}}
			@displayRootNode		=	{{this.displayRootNode}}
			@displayHierarchicalView= 	{{this.displayHierarchicalView}}
			@recordIdPath			=	"id"
			@parentIdPath			=	"parent_asset_type_id"
			@labelPath				=	"name"
			@data					=	{{this.data}} />
	`);
};

module('Integration | Component | ui-components/tree-view', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	let sinon;

	hooks.beforeEach(function () {
		sinon = getSinonContext();
		this.server.createList('asset-type', 10, 'cloud');
	});

	test('should be able to render default tree view with flat dataset', async function (assert) {
		await renderComponent(this, sinon, { selectedNodeId: 1, displayRootNode: true });
		assert.ok(treeViewPage.treeNode[0].isVisible, 'Tree view is visible');
		assert.ok(treeViewPage.treeNode[0].isNodeActive, 'Node is active');
		assert.equal(treeViewPage.treeNode[0].children.count, 0, 'No of childrens from current level is 0 when collapsed');
	});

	test('should be able to expand and collapse tree view', async function (assert) {
		await renderComponent(this, sinon);
		assert.equal(treeViewPage.treeNode[0].isNodeExpanded, 'false', 'Node is collapsed by default');
		await treeViewPage.treeNode[0].toggle();
		assert.equal(treeViewPage.treeNode[0].isNodeExpanded, 'true', 'Node is expanded');
		assert.equal(treeViewPage.treeNode[0].children.count, +treeViewPage.treeNode[0].level, 'No of childrens from current level');
		await treeViewPage.treeNode[0].toggle();
		assert.equal(treeViewPage.treeNode[0].isNodeExpanded, 'false', 'Node is collapsed again');
		assert.equal(treeViewPage.treeNode[0].children.count, 0, 'On collapse, children nodes are removed');
	});

	test('should trigger a callback event when a node is clicked', async function (assert) {
		const spy = sinon.spy(),
			_treeData = [{ id: 20, label: 'Node 1', children: [] }];

		await renderComponent(this, sinon, { onNodeClick: spy, _treeData });
		await treeViewPage.treeNode[0].clickNode();
		
		assert.ok(spy.calledOnceWithMatch({id: 20}), 'onNodeClick event was triggered');
	});

	test('should not throw an error if component data is null || undefined', async function (assert) {
		await renderComponent(this, sinon, { data: null });
		assert.notOk(treeViewPage.treeNode[0].isVisible, 'Tree is not visible, because of no data');
	});
});
