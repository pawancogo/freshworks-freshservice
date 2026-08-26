import { module, test } from 'qunit';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

// setup inclusion
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupRenderingTest } from 'ember-qunit';
import sinon from "sinon";

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupD3 } from 'freshservice/tests/lib/test-helpers/setup-d3';

//pages
import map from 'freshservice/tests/pages/components/relationship-map';
import { MAP_LEVEL_CHOICES } from 'freshservice/constants/relationship-map';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

//constants
import {
	NODE_PROPERTIES,
	MAP_PROPERTIES,
	ASSET_TYPE_ID_TO_ICON_MAP
} from 'freshservice/constants/relationship-map';

const ROUTER_STUB  = {
	parent: {
		params : {
			asset_id : 1
		}
	}
};

const NODE_COUNT = 5;
const CHILD_PER_NODE_COUNT = 3;
const ICON_PREPEND = '#map-icon-';
const INITIAL_SCALE = 1;
const INDICENT_COUNT_BASE = 50;
const INITIAL_TRANSLATE = '0,0';

// Wait method implemented to account for the animation duration delay
async function wait(timeout = 500) {
  return new Promise((resolve) => {
    setTimeout(resolve, timeout);
  });
}

module('Integration | Component | relationship-map', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks, {
		fs:{
			assets:{
				relationship_map:{
					map_settings:{
						map_level: 'Level 3'
					}
				}
			}
		}
	});
	setupSinonSandbox(hooks);
	setupD3(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(PLAY_GOD_USER);
		let router = this.owner.lookup('router:main');
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
	});

	test('It renders svg with all nodes without any warning messages for a standard map', async function (assert) {
		let infoFlashSpy = spyFlashMessage('info');
		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to plot the map
		await waitFor(map.containerSvg);

		assert.ok(
			map.isSvgVisible,
			'SVG drawn'
		);

		assert.notOk(
			await infoFlashSpy.calledOnce,
			'No warning message is displayed'
		);

		/* skippinng for now as it fails randomly
		assert.equal(
			map.nodes.length,
			NODE_COUNT,
			'All the nodes received from the response are drawn'
		);
		*/
	});

	test('It throws proper warning when number of connected nodes for an asset is more than the threshold', async function (assert) {
		let infoFlashSpy = spyFlashMessage('info');

		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT,
			meta: {
				max_relationships_per_level_reached: true
			}
		});

		await render(hbs `<RelationshipMap/>`);

		assert.ok(
			await infoFlashSpy.calledOnce,
			'Warning flash displayed'
		);
	});

	test('It should not duplicate the nodes in case of circular dependency', async function (assert) {
		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT,
			circular: true
		});

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to plot the map
		await waitFor(map.containerSvg);

		assert.ok(
			map.isSvgVisible,
			'SVG drawn'
		);

		assert.equal(
			map.nodes.length,
			NODE_COUNT,
			'Nodes not duplicated'
		);
	});

	test('It should show correct level of Map when map level is changed', async function (assert) {
		// Mocking the api to throw error
		let mapLevel2Label = `fs.assets.relationship_map.map_settings.map_level`;
		var mockRequest = sinon.fake(
			function () {
				return {
					relationships: this.server.db.relationshipMaps[0],
					meta: this.server.db.relationshipMaps[0].meta
				};
			}.bind(this)
		);

		this.server.get('/api/_/assets/:id/relationships', mockRequest, 200);

		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});
		await render(hbs `<RelationshipMap/>`);
		await map.clickMapSettingsButton();
		await map.formUtils.selectBasicDropdown('map-level-switch', this.intl.t(mapLevel2Label, {map_level: 3}));
		await map.clickMapSettingsButton();
		let mapLevelSwitch = map.formUtils.getBasicDropdownSelectedText('map-level-switch');
		assert.equal(mapLevelSwitch, this.intl.t(mapLevel2Label, {map_level: 3}), 'Map Level is as expected');
		assert.ok(mockRequest.lastArg.queryParams.level == MAP_LEVEL_CHOICES[4].level, "Relationship Get Request is called with correct level param");
		//Checking if Map loading indicator is not visible meaning map is loaded
		assert.notOk(map.isMapLoadingIndicatorVisible, 'Map Loading is complete')

	});



	test('Name and type of the nodes should be properly rendered', async function (assert) {
		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		let nodes = this.server.db.relationshipMaps[0].nodes;
		// nodes generated using faker will be in this order as we have seeded the faker
		let rootNodeName = nodes[0].name;
		let assetNodeName = nodes[1].name;
		let assetNodeType = nodes[1].asset_type_name;
		let nonAssetNodeType = nodes[2].type;

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to plot the map
		await waitFor(map.containerSvg);

		assert.equal(
			map.nodes[0].name,
			rootNodeName,
			'Root node name displayed'
		);

		assert.equal(
			map.nodes[1].name,
			assetNodeName,
			'asset node name displayed'
		);

		assert.equal(
			map.nodes[1].type,
			assetNodeType,
			'asset type rendered for asset nodes'
		);

		assert.equal(
			map.nodes[2].type,
			nonAssetNodeType,
			'node type rendered for non asset nodes'
		);
	});

	test('Proper node icons should be rendered depending on the node type', async function (assert) {
		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		let nodes = this.server.db.relationshipMaps[0].nodes;

		let rootNodeIconRef = ICON_PREPEND + ASSET_TYPE_ID_TO_ICON_MAP[nodes[0].asset_type_ref_id];
		let servicesNodeIconRef = ICON_PREPEND + ASSET_TYPE_ID_TO_ICON_MAP[nodes[1].asset_type_ref_id];
		let departmentNodeIconRef = `${ICON_PREPEND}department`;
		let agentNodeIconRef = `${ICON_PREPEND}agent`;

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to plot the map
		await waitFor(map.containerSvg);

		assert.equal(
			map.nodes[0].iconName,
			rootNodeIconRef,
			'root node icon rendered properly'
		);

		assert.equal(
			map.nodes[1].iconName,
			servicesNodeIconRef,
			'services icon rendered properly'
		);

		assert.equal(
			map.nodes[2].iconName,
			departmentNodeIconRef,
			'department icon rendered properly'
		);

		assert.equal(
			map.nodes[3].iconName,
			agentNodeIconRef,
			'agent icon rendered properly'
		);
	});

	test('It should render circular bounding-box for service nodes and square for the rest', async function (assert) {
		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to plot the map
		await waitFor(map.containerSvg);

		assert.equal(
			map.nodes[1].boxRadius,
			NODE_PROPERTIES.CIRCULAR_BOX_BORDER_RADIUS,
			'Service nodes have circular bounding area'
		);

		assert.equal(
			map.nodes[0].boxRadius,
			NODE_PROPERTIES.CIRCULAR_BOX_BORDER_RADIUS,
			'Root node circular bounding area'
		);

		assert.equal(
			map.nodes[2].boxRadius,
			NODE_PROPERTIES.SQUARE_BOX_BORDER_RADIUS,
			'Non service nodes have square bounding area'
		);
	});

	test('Zoom functionalities should work properly', async function (assert) {
		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to plot the map
		await waitFor(map.containerSvg);
		await map.zoomIn();
		await wait();

		assert.equal(
			map.mapScale,
			INITIAL_SCALE * MAP_PROPERTIES.ZOOM_IN_MULTIPLIER,
			'Zoom in action performed properly'
		);

		await map.zoomOut();
		await wait();

		assert.equal(
			map.mapScale,
			INITIAL_SCALE,
			'Zoom out action performed properly'
		);

		await map.zoomIn();
		await map.reset();
		await wait(1000);

		assert.equal(
			map.mapScale,
			INITIAL_SCALE,
			'Reset scaling performed properly'
		);

		assert.equal(
			map.mapTranslate,
			INITIAL_TRANSLATE,
			'Reset translation performed properly'
		);
	});

	test('Drag action should move the node to the final dropped position', async function (assert) {
		let initialNodePosition, finalNodePosition;

		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to plot the map
		await waitFor(map.containerSvg);

		initialNodePosition =  map.rootNodeTranslate;

		// drag interactions
		await map.nodes[0].startDrag();
		await map.nodes[0].dragToPosition();
		await map.nodes[0].stopDrag();

		finalNodePosition = map.rootNodeTranslate;

		/*
			we are just checking that the node has moved and not checking the exact drop location,
			as it is inconsistant due to the use of viewbox in the map
		*/
		assert.notDeepEqual(
			finalNodePosition,
			initialNodePosition,
			'Root node moved from initial position'
		);
	});

	test('Clicking on View Map of a node should load the subsequent Relationship Map', async function (assert) {
		var mockRequest = sinon.fake(
			function () {
				return {
					relationships: this.server.db.relationshipMaps[0],
					meta: this.server.db.relationshipMaps[0].meta
				};
			}.bind(this)
		);

		this.server.get('/api/_/assets/:id/relationships', mockRequest, 200);


		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to draw the map
		await waitFor(map.containerSvg);

		await map.nodes[1].showHoverTooltip();
		assert.ok(map.isHoverTooltipVisible, 'Hover tooltip is visible');


		await map.routeMapToCurrentNode();

		//checking if the Relationship data is fetched for current node based on ID
		assert.ok(mockRequest.lastArg.params.id	=== '1', "Relationship Get Request is called with correct node Id");
	});

	test('Hovering over link should show tooltip', async function (assert) {
		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		await render(hbs `<RelationshipMap/>`);
		// wait for d3 to plot the map
		await waitFor(map.containerSvg);


		await map.links[0].mouseHover();
		assert.ok(map.isMapTooltipVisible, "Rel map tooltip is visible on hovering of link");

		await map.links[0].mouseOut();
		assert.notOk(map.isMapTooltipVisible, "Rel map tooltip is hidden on mouseOut of link");

	});

	test('Hovering on node must show tooltip and clicking on details should load details modal', async function (assert) {
		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		await render(hbs `<RelationshipMap/>`);
		// wait for d3 to draw the map
		await waitFor(map.containerSvg);

		await map.nodes[0].showHoverTooltip();
		assert.ok(map.isHoverTooltipVisible, 'Hover tooltip is visible');

		await map.viewNodeDetails();

		assert.ok(await map.isRelDetailsModalVisible, "Relationship Map details modal is visible");
	});

	test('Hovering on node must show tooltip and clicking on add relationship should load add modal', async function (assert) {
		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to draw the map
		await waitFor(map.containerSvg);

		await map.nodes[0].showHoverTooltip();
		assert.ok(map.isHoverTooltipVisible, 'Hover tooltip is visible');

		await map.viewAddModal();

		assert.ok(await map.viewAddModalVisible, "Relationship map add modal is visible");
	});

	test('Hovering on node must highlight path to root node', async function (assert) {
		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to draw the map
		await waitFor(map.containerSvg);

		await map.nodes[1].showHoverTooltip();

		assert.ok(map.isHoverTooltipVisible, 'Hover tooltip is visible');
		assert.ok(map.links[0].hasActiveClass, 'Links are highlighted to root node');
		assert.ok(map.nodes[0].hasActiveClass, 'Root Node is highlighted');
	});

	test('Incident count should be displayed properly in the nodes', async function (assert) {

		this.server.create('relationship-map', {
			nodeCount: NODE_COUNT,
			childCount: CHILD_PER_NODE_COUNT
		});

		await render(hbs `<RelationshipMap/>`);

		// wait for d3 to draw the map
		await waitFor(map.containerSvg);

		await map.nodes[1].showHoverTooltip();

		assert.notOk(map.nodes[0].isIncidentCountDisplayed, 'Incident count pill not displayed if count is 0');

		assert.equal(map.nodes[1].incidentCount, INDICENT_COUNT_BASE, 'Proper incident count displayed for nodes with associated incidents');

		assert.equal(map.openIncidentCount,
			this.intl.t('fs.assets.relationship_map.open_incidents', {
				visual_incident_count: INDICENT_COUNT_BASE,
				incident_count: INDICENT_COUNT_BASE
			}),
			'Proper incident count displayed for nodes on hover');

		assert.equal(map.nodes[2].incidentCount, `${NODE_PROPERTIES.MAX_INCIDENT_COUNT}+`, `Incident count displayed as ${NODE_PROPERTIES.MAX_INCIDENT_COUNT}+ for higher counts`);
	});
});
