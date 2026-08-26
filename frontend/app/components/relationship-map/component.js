import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { isEmpty } from '@ember/utils';

// Utils
import { dynamicImportD3 } from 'freshservice/utils/dynamic-auto-imports/d3';
import { openUrl } from 'freshservice/utils/common';
import { pluralize } from 'ember-inflector';
import { later, cancel } from '@ember/runloop';
import BrowserUtils from 'freshservice/utils/browser-utils';
import { HEALTH_STATUS_ENUM } from 'freshservice/constants/services/common';

// Constants
import {
	API_MAPPING,
	MAP_DIMENSIONS,
	MAP_PROPERTIES,
	NODE_PROPERTIES,
	MAP_LEVEL_CHOICES,
	ROOT_NODE_PROPERTIES,
	ASSET_TYPE_ID_TO_ICON_MAP,
	RTL_LOCALES,
	MAP_ORIENTATION,
	ENTITY_TYPE
} from 'freshservice/constants/relationship-map';

export default class RelationshipMap extends Component {
	// Services
	@service router;
	@service fetch;
	@service flashMessages;
	@service intl;
	@service currentUser;
	@service currentAccount;
	@storageFor('sam-relationship') localStore;

	// Tracked
	@tracked level = this.args.level || 3;
	@tracked mapLoaded = false;
	@tracked rootNode = {};
	@tracked currentOrientationLabel = this.intl.t(this.mapOrientation.vertical.label);
	@tracked currentLinkData = null;
	@tracked nodeHovered;
	@tracked hoveredNodeData = {};
	@tracked showNodeActions = false;
	@tracked toggleModal = false;
	@tracked isAddModal = false;


	// Class properties
	nodeArray = [];
	linkArray = [];
	currentHoverNodeStream = null;
	width = null;
	height = null;
	d3 = null;
	tooltipDiv = null;
	nodeActionsDiv = null;
	hideNodeActions = null;
	isNodeDragged = null;
	mapAspectRatio = null;
	mapLevelChoices = MAP_LEVEL_CHOICES;
	mapOrientation = MAP_ORIENTATION;
	zoom = null; // Used as a ref to pan/zoom behaviour
	mapSVG = null; // The base svg in which the map is rendered
	currentLocale = this.currentUser.language || this.currentAccount.language;

	// Constructor
	constructor() {
		super(...arguments);
		this.loadRelationshipMap();
		//Adding the below event to reload the relationship data of current node when Browser Back Button is pressed
		if ( this.reloadOnRouteChange ) {
			this.router.on('routeDidChange', this, this.onRouteChange);
		}
	}

	// Getters
	get qpLocalStoreKey() {
		return `qp:${this.currentAccount.id}:${this.currentUser.userId}`;
	}

	get showMapHeader() {
		return isEmpty(this.args.showMapHeader) ? true : this.args.showMapHeader;
	}

	get navigationOnError() {
		return isEmpty(this.args.navigationOnError) ? true : this.args.navigationOnError;
	}

	get attachNodeEvents() {
		return isEmpty(this.args.attachNodeEvents) ? true : this.args.attachNodeEvents;
	}

	get showMapProps() {
		return isEmpty(this.args.showMapProps) ? true : this.args.showMapProps;
	}

	get showTooltip() {
		return isEmpty(this.args.showTooltip) ? true : this.args.showTooltip;
	}

	get entityID() {
		return this.router.currentRoute.parent.params.asset_id ?
		this.router.currentRoute.parent.params.asset_id :
		this.router.currentRoute.params.sam_id
	}

	get entityType() {
		if (this.router.currentRoute.parent.params.asset_id || this.args.serviceId) {
				return pluralize(this.router.currentRoute?.name === 'services.relationship-map' ? ENTITY_TYPE.SERVICE : ENTITY_TYPE.ASSET);
		} else {
			return pluralize(ENTITY_TYPE.SOFTWARE);
		}
	}

	get relationshipMapUrl() {
		return `${this.entityType}/${this.args.serviceId || this.entityID}/relationships?level=${this.level}`;
	}

	get sourceNodeName() {
		let source = this.currentLinkData.stream == API_MAPPING.DOWNSTREAM_LINK_TYPE ?  this.currentLinkData.source : this.currentLinkData.target;
		return source.name;
	}

	get manageAssetsPermission() {
		return this.currentUser.hasAbility('manage_ci');
	}

	get showAddRelationship() {
		return !this.hoveredNodeData.gray_out && this.manageAssetsPermission;
	}

	get showViewRelationshipMap(){
		//Hide show relationship map button for root node
		return this.hoveredNodeData.id !== this.rootNode.id && [NODE_PROPERTIES.NODE_TYPE_ASSET, NODE_PROPERTIES.NODE_TYPE_APPLICATION].indexOf(this.hoveredNodeData.type) > -1;
	}

	get reloadOnRouteChange() {
		return isEmpty(this.args.reloadOnRouteChange) ? true : this.args.reloadOnRouteChange;
	}

	get showIncidentCount() {
		return this.hoveredNodeData.open_incidents_count && this.hoveredNodeData.open_incidents_count > 0
	}

	get showMapBanner() {
		const localStoreData = this.localStore.get(this.qpLocalStoreKey) || {};
		return !localStoreData.map_hide_banner;
	}

	get hoveredNodeIncidentCount() {
		return this.visualIncidentCount(this.hoveredNodeData);
	}

	get targetNodeName() {
		let target = this.currentLinkData.stream == API_MAPPING.UPSTREAM_LINK_TYPE ?  this.currentLinkData.source : this.currentLinkData.target;
		return target.name;
	}

	get currentLevelLabel() {
		return this.intl.t('fs.assets.relationship_map.map_settings.map_level',{map_level : this.level});
	}

	get AssetType() {
		return this.rootNode.asset_type_name;
	}

	get hoveredNodeType() {
		let hoveredNodeData = this.hoveredNodeData;
		let MSPNodeData =this.isMSPEnabled ? this.mspenabledNode(hoveredNodeData.type) : hoveredNodeData.type ;
		return hoveredNodeData.type === NODE_PROPERTIES.NODE_TYPE_ASSET
			? hoveredNodeData.asset_type_name : MSPNodeData;
	}

	get isMSPEnabled(){
		return this.currentAccount.hasFeature('msp_plugin');
	}

	mspenabledNode(data){
		let type=data;

		if (data === 'department'){
			type = this.intl.t('fs.common.department_msp');
		}else if (data === 'requester'){
			type = this.intl.t('fs.modules.Contact');
		}

		return type;
	}

	get AssetName() {
		return this.rootNode.name;
	}

	get isRTL() {
		return RTL_LOCALES.includes(this.currentLocale);
	}

	// Methods

	/*
		This method triggers the api call, performs data manipulation and feeds the data
		to d3. Data and plugins are fetched in parallel.
	*/
	loadRelationshipMap() {
		let fetchDataPromise = this.fetchData();
		let fetchPluginsPromise = this.fetchD3Plugins();

		Promise.all([fetchDataPromise, fetchPluginsPromise]).then(() => {
			this.contructRelationshipTree();
		});

	}

	/*
		This method fetches the required d3 plugins
	*/
	fetchD3Plugins(){
		return dynamicImportD3('zoom', 'drag', 'selection', 'hierarchy', 'shape').then(d3 => this.d3=d3);
	}

	/*
		This method fetches data from backend and performs data manipulation
	*/
	fetchData() {
		let promise = null;
		if ( isEmpty(this.args.relationshipData) ) {
			promise = this.fetch.request(this.relationshipMapUrl);
		} else {
			promise = Promise.resolve(this.args.relationshipData);
		}
		return promise
			.then((data) => {
				this.constructNestedData(data);
			}).catch((error) => {
				if ( this.navigationOnError ) {
					error.code === 'access_denied' ? openUrl('403.html') : openUrl('404.html');
				}
			});
	}

	/*
		This method converts the flat structure of the node into nested structure
		to feed d3. Also adds relevant node references to links and viseversa

		DO NOT MODIFY THIS METHOD without doing profiling. may result in page being unresponsive for higher loads
	*/
	constructNestedData(data) {
		let relationships = data.relationships, meta = data.meta;
		this.nodeArray = relationships.nodes;
		this.linkArray = relationships.edges;
		this.rootNode = this.nodeArray[0];
		if(meta.max_relationships_per_level_reached) {
			this.flashMessages.info(this.intl.t('fs.assets.relationship_map.node_limit_exceed_warning'), { timeout: 5 * 1000 });
		}
		let source, target, isUpStream, isDownStream, presentAsDownstreamNode, presentAsUpstreamNode, targetToAdd, sourceToAdd,
			skipNodeCreation;

		this.linkArray.forEach((link, index) => {

			isUpStream = link.stream === API_MAPPING.UPSTREAM_LINK_TYPE;
			isDownStream = link.stream === API_MAPPING.DOWNSTREAM_LINK_TYPE;

			/*
				Below condition added as we are getting linkArray in order and source/target tends to be
				same for adjacent links. Hence we want to avoid nodeArray Iteration in that scenario
			*/
			if (!index || isUpStream || (link.source_id !== this.linkArray[index-1].source_id)) {
				source = this.nodeArray.find(node => node.id == link.source_id);
			}
			if (!index || isDownStream || (link.target_id !== this.linkArray[index-1].target_id)) {
				target = this.nodeArray.find(node => node.id == link.target_id);
			}

			// creating a temporary id
			link.id = index;

			// adding reference to source and target in the link for hover interactions
			link.source = source;
			link.target = target;

			if (source && target) {
				/*
					below condition added for circular dependency and multi-parent scenarios
					First we check whether the node to be added to the map is already present in the map as an upstream or
					downstream node
				*/
				presentAsDownstreamNode = link.stream == API_MAPPING.UPSTREAM_LINK_TYPE ? source.presentAsDownstreamNode : target.presentAsDownstreamNode;
				presentAsUpstreamNode = link.stream == API_MAPPING.UPSTREAM_LINK_TYPE ? source.presentAsUpstreamNode : target.presentAsUpstreamNode;

				this.initialiseNodeProperties(source, target);

				source.childConnectors.push(link);
				target.parentConnectors.push(link);

				/*
					We create a clone of any node that is already present in the map, with 'hide:true' to ensure that, the
					particular node is hidden but its child nodes in both directions are visible.

					For eg: if a node is already present as downstrem node, but if it is again added as an upstream node,
						the node will not be duplicated and will be plotted only as a downstrem node, but the child nodes to this
						node will be displayed even if they are in the upstream direction.
				*/
				targetToAdd = presentAsDownstreamNode || presentAsUpstreamNode
					? { hide: true, ...target }
					: target;

				sourceToAdd = presentAsDownstreamNode || presentAsUpstreamNode
					? { hide: true, ...source }
					: source;

				skipNodeCreation = (isDownStream && presentAsDownstreamNode)
					|| (isUpStream && presentAsUpstreamNode);

				if(!skipNodeCreation) {
					if(isDownStream && (targetToAdd.id !== this.rootNode.id)) {
						source.childrenForTreeConstruction.push(targetToAdd);
					}
					if(isUpStream && (sourceToAdd.id !== this.rootNode.id)) {
						target.parentsForTreeConstruction.push(sourceToAdd);
					}
				}

				// set present in map flags separately for both directions
				isDownStream
					? source.presentAsDownstreamNode = target.presentAsDownstreamNode = true
					: source.presentAsUpstreamNode = target.presentAsUpstreamNode = true;
			}
		});
	}

	/*
		This method is used to initialise node properties
	*/
	initialiseNodeProperties(source, target) {

		// maintain separate properties for circular dependency and multi-parent scenarios
		this.initialiseEmptyArray(source, 'childrenForTreeConstruction');
		this.initialiseEmptyArray(source, 'childConnectors');
		this.initialiseEmptyArray(target, 'parentsForTreeConstruction');
		this.initialiseEmptyArray(target, 'parentConnectors');
	}

	/*
		This method is used to initialise arrays
	*/
	initialiseEmptyArray(object, arrayName) {
		if (!object[arrayName]) {
			object[arrayName] = [];
		}
	}

	/*
		This method uses d3 to draw the map
	*/
	contructRelationshipTree() {
		this.tooltipDiv = this.d3.select('.map-tooltip');
		this.nodeActionsDiv = this.d3.select('.node-hover-actions');
		let tree = this.d3.tree().nodeSize(MAP_PROPERTIES.NODE_SIZE);

		// We are creating 2 different maps as d3 support unidirectional tree but ours is a double tree structure
		let downstreamMap = tree(this.d3.hierarchy(this.rootNode, function(d){return d.childrenForTreeConstruction;}));
		let upstreamMap = tree(this.d3.hierarchy(this.rootNode, function(d){return d.parentsForTreeConstruction;}));

		// skip the duplicate nodes while finding descendants
		let downstreamNodes = downstreamMap.descendants().filter(node => !node.data.hide);
		let upstreamNodes = upstreamMap.descendants().filter(node => !node.data.hide);

		this.calculateMapDimensions(downstreamNodes, upstreamNodes);

		/*
			Duplicate links are provided from backend with 'hidden': true, so that we can use it
			in calculation of nested data, but the links are not drawn in the map.
		*/
		this.linkArray = this.linkArray
			.filter(link => !link.hidden)
			.map(link => this.calculateLinkData(link));

		this.drawRelationshipTree(downstreamNodes, upstreamNodes);
	}

	/*
		This method draws the tree
	*/
	drawRelationshipTree(downstreamNodes, upstreamNodes) {
		let translateGroup = this.calculateRootNodePosition(),
		gContainer,
		panContainer,
		nodeData;

		// create svg with viewbox
		this.mapSVG = this.d3.select('.relationship-map-svg');

		this.d3.select('.pan-container').remove();

		// container used for pan/zoom purpose
		panContainer = this.mapSVG.append('g').attr('data-test-id', 'pan-container').attr('class','pan-container');

		// append and translate the container g tag, the tag will be horizontally centered horizontally and vertically
		gContainer = panContainer.append('g').attr('transform', `translate(${translateGroup.x}, ${translateGroup.y})`);

		// remove root node from upstreamNodes
		upstreamNodes.shift();

		// combine upstrean and downstream nodes
		nodeData = [...downstreamNodes, ...upstreamNodes];

		this.drawNodes(gContainer, nodeData);

		this.drawLinks(gContainer, this.linkArray);

		this.mapLoaded = true;

		this.resizeSVG();

		this.implementPanZoom(panContainer);
	}

	/*
		This method is used to fix the position of root node
		We tranlste the g container so that the whole map moves along with it
	*/
	calculateRootNodePosition() {
		let translate = {};

		translate.x = this.width/2;
		translate.y = this.height/2;

		return translate;
	}

	/*
		This method is used to resize the base svg
	*/
	resizeSVG() {
		return this.mapSVG.attr('viewBox', `0 0 ${this.width} ${this.height}`)
			.attr('preserveAspectRatio', this.mapAspectRatio);
	}

	/*
		This method adds ellipsis to node properties
	*/
	ellipsis(text, maxChar = MAP_PROPERTIES.MAX_NODE_NAME_CHAR) {
		return (text.length > maxChar) ? `${text.substring(0, maxChar-2)}...` : text;
	}

	/*
		This method is used generate informative aria-labels for the nodes along with the connection
	*/
	generateA11yLabels( nodeDetails, index) {
		let nodeName = nodeDetails.data.name,
			parentName = nodeDetails.parent && nodeDetails.parent.data.name,
			nodeType = nodeDetails.data.type,
			parentType = nodeDetails.parent && nodeDetails.parent.data.type,

			connectionName = nodeDetails.data.y > 0 // check whether the sibling node is above/below the root node
				? nodeDetails.data.parentConnectors && nodeDetails.data.parentConnectors[0].relationship_name
				: nodeDetails.data.childConnectors && nodeDetails.data.childConnectors[0].relationship_name;

		return index === ROOT_NODE_PROPERTIES.INDEX
			? this.intl.t('fs.assets.relationship_map.root_node_label', {
				node_name: nodeName,
				node_type: nodeType
			})
			: this.intl.t('fs.assets.relationship_map.sibling_node_label', {
				node_name: nodeName,
				node_type: nodeType,
				parent_name: parentName,
				parent_type: parentType,
				connection_name: connectionName
			})
	}

	/*
		This method is used to draw the nodes
	*/
	drawNodes(gContainer, nodeData) {
		let nonRootNodes,
		hoverOffset = MAP_PROPERTIES.NODE_ICON_SIZE/2 + NODE_PROPERTIES.HOVER_BOX_PADDING;

		let nodes = gContainer.selectAll('.node')
			.data(nodeData)
			.enter()
			.append('g')
			.classed('node-wrapper', true)
			.classed('gray-out', d => d.data.gray_out)
			.classed('health-impacted-node', d => d.data.health === HEALTH_STATUS_ENUM.needs_attention)
			.attr('id', d => `node-${d.data.id}`)
			.attr('data-test-id', 'map-nodes')
			.attr('role', 'text')
			.attr('aria-label', (data, index) => this.generateA11yLabels(data, index))
			.attr('tabindex', '0')
			.attr('transform', d => `translate(${d.x}, ${d.y})`);

		if ( this.attachNodeEvents ) {
			nodes.on('mouseover focus', this.onNodeHover.bind(this))
			.on('mouseout blur', this.onNodeHover.bind(this))
			.on('click', this.onNodeClick.bind(this))
			.style({ cursor: 'pointer' });
		}

		let dragHandler = this.d3.drag()
			.on('start', (event, { data }) => {
				this.nodeHovered = false;
				this.isNodeDragged = true;
				this.d3.select(`#node-${data.id} .node-hover-box`).classed('node-hovered', false);
			})
			.on('drag', (event, data) => {
				// Using arrow function before calling implementDragInteractions so that 'this' context will be retained
				this.implementDragInteractions(event, data);
				this.d3.select(`#node-${data.data.id}`).classed('node-dragged', true);
			})
			.on('end', (event, { data }) => {
				this.d3.select(`#node-${data.id}`).classed('node-dragged', false);
				this.isNodeDragged = false
			});

		// separate handling for the root node
		this.drawRootNode(nodes.filter(":first-child"));

		// remove root node, as it needs to be handled separately
		nonRootNodes = nodes.filter(":not(:first-child)")

		// adds hover box to the nodes
		nonRootNodes.append('rect')
			.attr('class', 'node-hover-box')
			.attr('x', () => this.isRTL ? -(NODE_PROPERTIES.HOVER_BOX_WIDTH - hoverOffset) : -hoverOffset)
			.attr('y', -hoverOffset)
			.attr('rx', d => this.calculateBorderRadius(d.data, true))
			.attr('ry', d => this.calculateBorderRadius(d.data, true))

		// adds bounding box for the icons
		nonRootNodes.append('rect')
			.attr('class', 'node-box')
			.attr('data-test-id', 'node-box')
			.attr('x', -MAP_PROPERTIES.NODE_ICON_SIZE/2)//
			.attr('y', -MAP_PROPERTIES.NODE_ICON_SIZE/2)
			.attr('rx', d => this.calculateBorderRadius(d.data))
			.attr('ry', d => this.calculateBorderRadius(d.data))
			.attr('width', MAP_PROPERTIES.NODE_ICON_SIZE)//
			.attr('height', MAP_PROPERTIES.NODE_ICON_SIZE)
			.attr('filter','url(#dropshadow)')

		// adds icons to the nodes
		nonRootNodes.append('svg')
			.classed('node-icon', true)
			.attr('x', -MAP_PROPERTIES.NODE_ICON_SIZE/4)
			.attr('y', -MAP_PROPERTIES.NODE_ICON_SIZE/4)
			.append('use')
			.attr('data-test-id', 'node-icon')
			.attr('xlink:href', d => `#map-icon-${this.getIcon(d.data)}`)

		// adds node name
		nonRootNodes.append('text')
			.attr('class', 'node-name')
			.attr('data-test-id', 'node-name')
			.attr('dy', '-3')
			.attr('dx', () => this.isRTL ? '-24' : '24')
			.text(d => this.ellipsis(d.data.name));

		nonRootNodes.append('text')
			.attr('class', 'node-type')
			.attr('data-test-id', 'node-type')
			.attr('dy', '11')
			.attr('dx', () => this.isRTL ? '-24' : '24')
			.text(d => {
				// node type will be displayed for non asset nodes, and asset type will be displayed for asset nodes
				const isSoftwareNode = d.data.type == NODE_PROPERTIES.NODE_TYPE_APPLICATION;
				let assetType = isSoftwareNode ? this.intl.t('fs.applications.list.software') : this.isMSPEnabled ? this.mspenabledNode(d.data.type) : d.data.type;
				let type = d.data.type === NODE_PROPERTIES.NODE_TYPE_ASSET ? d.data.asset_type_name : assetType;
				return this.ellipsis(type);
			});

		dragHandler(nodes);
		this.renderIncidentCount(nonRootNodes);
	}

	/*
		This method is used to show incident count for nodes in the map
	*/

	renderIncidentCount(nodes, isRoot) {
		let nodeWrapper = nodes.filter(d => d.data.open_incidents_count && d.data.open_incidents_count > 0);

		// Using foreign object as we are dropping IE support
		nodeWrapper.append('foreignObject')
			.attr('width', '32')
			.attr('height', '16')
			.attr('x', () => this.calculatePillXPosition(isRoot))
			.attr('y', '-16')
			.append('xhtml:div')
			.classed('incident-count', true)
			.attr('data-test-id', 'incident-count')
			.text(d => this.visualIncidentCount(d.data))
	}

	visualIncidentCount(nodeData) {
		return nodeData.open_incidents_count > NODE_PROPERTIES.MAX_INCIDENT_COUNT
			? `${NODE_PROPERTIES.MAX_INCIDENT_COUNT}+`
			: nodeData.open_incidents_count;
	}

	calculatePillXPosition(isRoot) {
		let direction = this.isRTL ? 'rtl' : 'ltr';

		return isRoot
			? ROOT_NODE_PROPERTIES.INCIDENT_POSITION[direction]
			: NODE_PROPERTIES.INCIDENT_POSITION[direction];
	}

	/*
		This method is used to draw the root node
	*/
	drawRootNode(rootNode) {
		let nodeTextWidth = 0,
		nodeText,
		boundingBox,
		hoverBox,
		nodeDetails,
		boundingBoxWidth,
		nodeDetailsWidth,
		hoverOffset,
		nodeName = this.rootNode.name;

		// add eliipsis to node name
		nodeName = this.ellipsis(nodeName, ROOT_NODE_PROPERTIES.MAX_NODE_NAME_CHAR);

		rootNode
			.classed('node-wrapper root-node', true)
			.classed('gray-out', d => d.data.gray_out)
			.classed('health-impacted-node', d => d.data.health === HEALTH_STATUS_ENUM.needs_attention)

		hoverBox = rootNode.append('rect')
			.attr('class', 'node-hover-box')
			.attr('y', -(MAP_PROPERTIES.NODE_ICON_SIZE/2 + NODE_PROPERTIES.HOVER_BOX_PADDING))
			.attr('rx', d => this.calculateBorderRadius(d.data, true))
			.attr('ry', d => this.calculateBorderRadius(d.data, true))

		boundingBox = rootNode.append('rect')
			.attr('class', 'node-box')
			.attr('data-test-id', 'node-box')
			.attr('y', -MAP_PROPERTIES.NODE_ICON_SIZE/2)
			.attr('rx', d => this.calculateBorderRadius(d.data))
			.attr('ry', d => this.calculateBorderRadius(d.data))
			.attr('height', MAP_PROPERTIES.NODE_ICON_SIZE)
			.attr('filter','url(#dropshadow)')

		// groups icon and text
		nodeDetails = rootNode.append('g')

		// adds icons to the nodes
		nodeDetails.append('svg')
			.attr('y', -MAP_PROPERTIES.NODE_ICON_SIZE/4)
			.attr('x', () => this.isRTL ? -12 : 0)
			.attr('class', 'root-node-details')
			.append('use')
			.attr('data-test-id', 'node-icon')
			.attr('xlink:href', d => `#map-icon-${this.getIcon(d.data)}`);

		// adds node name
		nodeText = nodeDetails.append('text')
			.attr('class', 'node-name')
			.attr('data-test-id', 'node-name')
			.attr('y', 4)
			.attr('x', () => this.isRTL
				? -ROOT_NODE_PROPERTIES.TEXT_OFFSET
				: ROOT_NODE_PROPERTIES.TEXT_OFFSET)
			.text(nodeName);

		nodeTextWidth = nodeText.node().getComputedTextLength();
		boundingBoxWidth = nodeTextWidth + ROOT_NODE_PROPERTIES.BOX_PADDING;
		nodeDetailsWidth = (nodeTextWidth + ROOT_NODE_PROPERTIES.TEXT_OFFSET)/2;
		hoverOffset = boundingBoxWidth/2 + NODE_PROPERTIES.HOVER_BOX_PADDING;

		// aliign and centre the bounding box
		boundingBox.attr('x', -boundingBoxWidth/2)
			.attr('width', boundingBoxWidth);

		hoverBox.attr('x', -hoverOffset)
			.attr('width', 2*hoverOffset);

		// aliign and centre icon and text
		nodeDetails.attr('transform', `translate(${this.isRTL ? nodeDetailsWidth : -nodeDetailsWidth}, 0)`);
		this.renderIncidentCount(nodeDetails, true);
	}

	/*
		This method is used to calculate the border radius for varous nodes
	*/
	calculateBorderRadius(node, isHoverCard) {
		let icon = this.getIcon(node),
			isCircular = (icon === NODE_PROPERTIES.NODE_TYPE_SERVICE) || (node.id === this.rootNode.id),
			circularBorderRadius = isHoverCard ? NODE_PROPERTIES.HOVER_BOX_BORDER_RADIUS : NODE_PROPERTIES.CIRCULAR_BOX_BORDER_RADIUS;

		return isCircular ? circularBorderRadius : NODE_PROPERTIES.SQUARE_BOX_BORDER_RADIUS;
	}

	/*
		This method is used to get icon name for the nodes
	*/
	getIcon(node) {
		let iconName = node.type;

		if(node.type === NODE_PROPERTIES.NODE_TYPE_ASSET) {
			iconName = ASSET_TYPE_ID_TO_ICON_MAP[node.asset_type_ref_id] || NODE_PROPERTIES.NODE_TYPE_CUSTOM_ASSET;
		}

		return iconName;
	}

	/*
		This method is used to implement drag interactions to nodes
	*/
	implementDragInteractions(event, { data }) {
		let newCoordinates;
		data.x += +event.dx; // update the change in coordinates to node data
		data.y += +event.dy; // update the change in coordinates to node data

		newCoordinates = {
			x: data.x,
			y: data.y
		};

		this.d3.select(`#node-${data.id}`).attr('transform', function () {
			return `translate(${newCoordinates.x}, ${newCoordinates.y})`;
		});

		this.modifyLinksOnDrag(data.childConnectors, newCoordinates);
		this.modifyLinksOnDrag(data.parentConnectors, newCoordinates, true);
	}

	/*
		This method is used to move the links along with the nodes on drag
	*/
	modifyLinksOnDrag (connectors, currentNodeCoordinates, isParentConnector) {
		if(connectors) {
			connectors.forEach(link => {
				let connectedNode = isParentConnector ? link.source : link.target,

				connectedNodeCoordinates = {
					x: connectedNode.x,
					y: connectedNode.y
				},

				linkData = this.calculateLinkData({
					source: isParentConnector ? connectedNodeCoordinates : currentNodeCoordinates,
					target: isParentConnector ? currentNodeCoordinates : connectedNodeCoordinates
				}),

				linkPath = this.linkPathGenerator(linkData);

				this.d3.selectAll(`.link-${link.id}`).attr('d', linkPath);
			})
		}
	}

	/*
		This method is generates link path during initial render and on drag
	*/
	linkPathGenerator(link) {
		let linkGenerator = link.isHorizontal ? this.d3.linkHorizontal : this.d3.linkVertical;

		return linkGenerator()
			.x(d => d.x)
			.y(d => d.y)(link);
	}

	/*
		This method is used to draw the links
	*/
	drawLinks(gContainer, linkData) {

		gContainer.append('g')
			.attr('stroke-width', MAP_PROPERTIES.LINK_STROKE_WIDTH)
			.attr('data-test-id', 'map-links')
			.attr('class', 'map-links')
			.selectAll('g')
			.data(linkData)
			.join(group => {
				let linkContainer = group.append('g')
					.attr('class', 'map-link')
					.attr('data-test-id', 'map-link')
					.attr('data-source-id', d => d.linkData.source.id)
					.attr('data-target-id', d => d.linkData.target.id);

				linkContainer.append('path')
					.attr('fill', 'none')
					.attr('d', link => this.linkPathGenerator(link))
					.attr('id', d => `link-${d.id}`)
					.attr('class', d => `link-${d.id}`);

				//Adding transparent path to increase hover area of path
				linkContainer.append('path')
					.attr('data-test-id', 'node-link')
					.attr('fill', 'none')
					.attr('class', d => `transparent-link link-${d.id}`)
					.attr('stroke-width', MAP_PROPERTIES.TRANSPARENT_LINK_STROKE_WIDTH)
					.attr('d', link => this.linkPathGenerator(link))
					.on('mouseover', this.onMouseHover.bind(this))
					.on('mouseout', this.onMouseOut.bind(this));

				linkContainer.append('text')
					.attr('class', 'link-arrow-head')
					.on('mouseover', this.onMouseHover.bind(this))
					.on('mouseout', this.onMouseOut.bind(this))
					.attr('dy', () => BrowserUtils.isCurrentBrowser('IE') || BrowserUtils.isCurrentBrowser('Edge') ? '11.2' : '8.7')
					.append('textPath')
					.attr('xlink:href', d => `#link-${d.id}`)
					.attr('startOffset', '60%')
					.attr('text-anchor', 'middle')
					.text(MAP_PROPERTIES.ARROW_HEAD);


				linkContainer.append('text')
					.attr('class', 'link-arrow-tail')
					.on('mouseover', this.onMouseHover.bind(this))
					.on('mouseout', this.onMouseOut.bind(this))
					.attr('dy', () => BrowserUtils.isCurrentBrowser('IE') || BrowserUtils.isCurrentBrowser('Edge') ? '1.7' : '2.1')
					.attr('dx', d => d.linkData.stream === API_MAPPING.DOWNSTREAM_LINK_TYPE ? 8 : -6.5)
					.append('textPath')
					.attr('xlink:href', d => `#link-${d.id}`)
					.attr('startOffset', '60%')
					.attr('text-anchor', 'middle')
					.text(MAP_PROPERTIES.ARROW_TAIL);
			});
	}

	/*
		This method is used to manipulate the link data to the format acceptable by d3.linkVertical()
	*/
	calculateLinkData(link) {
		let sourceX = link.source.x,
			sourceY = link.source.y,
			targetX = link.target.x,
			targetY = link.target.y,
			offset = MAP_PROPERTIES.NODE_ICON_SIZE/2,
			isLinkHorizontal = sourceY >= targetY;

		let sourceBottomEdge = {
			x: sourceX,
			y: sourceY + offset
		}

		let targetTopEdge = {
			x: targetX,
			y: targetY - offset
		}

		return {
			id: link.id,
			source: sourceBottomEdge,
			target: targetTopEdge,
			isHorizontal: isLinkHorizontal,
			linkData: link
		}
	}

	/*
		This method calculates the height and width of the map
	*/
	calculateMapDimensions(downstreamNodes, upstreamNodes) {

		let height, width,
		dimensions = {
			minX: 0,
			minY: 0,
			maxX: 0,
			maxY: 0
		};

		upstreamNodes.forEach((node) => {
			this.flipUpstreamNodes(node);
			this.copyDimensionsToData(node);
			this.calculateExtremes(node, dimensions);
		});

		downstreamNodes.forEach((node) => {
			this.copyDimensionsToData(node);
			this.calculateExtremes(node, dimensions);
		});

		dimensions.minY = Math.abs(dimensions.minY);
		dimensions.minX = Math.abs(dimensions.minX);

		/*
			Max distance of a leaf from root will be multiplied by 2 to calculate the height and width,
			so that the root node is alligned in the middle
		*/
		height = dimensions.maxY > dimensions.minY ? dimensions.maxY*2: dimensions.minY*2;
		width = dimensions.maxX > dimensions.minX ? dimensions.maxX*2: dimensions.minX*2;

		/*
			Add min width and height to the map
		*/

		this.width = (width + MAP_DIMENSIONS.BUFFER) > MAP_DIMENSIONS.SVG_MIN_WIDTH ? width + width*MAP_DIMENSIONS.MAP_HORIZONTAL_MARGIN_PERCENT/100 : MAP_DIMENSIONS.SVG_MIN_WIDTH;
		this.height = (height + MAP_DIMENSIONS.BUFFER) > MAP_DIMENSIONS.SVG_MIN_HEIGHT ? height + height*MAP_DIMENSIONS.MAP_VERTICAL_MARGIN_PERCENT/100 : MAP_DIMENSIONS.SVG_MIN_HEIGHT;

		this.mapAspectRatio = (this.width > 2*this.height)
			? 'xMidYMid slice'
			: 'xMidYMid meet';
	}

	/*
		This method is used to calculate the max and min, x and y values of the nodes
	*/
	calculateExtremes(node, dimensions) {

		if(node.x < dimensions.minX) {
			dimensions.minX = node.x;
		} else if (node.x > dimensions.maxX) {
			dimensions.maxX = node.x;
		}

		if(node.y < dimensions.minY) {
			dimensions.minY = node.y;
		} else if (node.y > dimensions.maxY) {
			dimensions.maxY = node.y;
		}
	}

	/*
		This method flips the position for upstream nodes
	*/
	flipUpstreamNodes(node) {
		node.y = -node.y;
	}

	/*
		This method copies the dimensions to the node data. This is required for the proper
		construction of links
	*/
	copyDimensionsToData(node) {
		node.data.x = node.x;
		node.data.y = node.y;
	}

	/*
		Imlpements zoom behaviour
	*/
	implementPanZoom(panContainer) {
		this.zoom = this.d3.zoom()
			.scaleExtent(MAP_PROPERTIES.MAP_SCALE)
			.on('zoom', ({transform}) => panContainer.attr('transform', transform))
			.on('start', () => {
				this.nodeHovered = false;
				this.isNodeDragged = true;
				this.mapSVG.style("cursor", "move");
			})
			.on('end', () => {
				this.isNodeDragged = false;
				this.mapSVG.style("cursor", "default");
			});
		if ( this.args.initialZoomLevel ) {
			const offsetWidth = (this.width - this.args.initialZoomLevel * this.width) / 2;
			const offsetHeight = (this.height + 20 - this.args.initialZoomLevel * this.height) / 2;
			this.mapSVG.call(this.zoom.transform, this.d3.zoomIdentity.translate(offsetWidth, offsetHeight)
                .scale(this.args.initialZoomLevel)
			);
		}
		this.mapSVG.call(this.zoom);
		if ( this.args.disableZoomOnScroll ) {
			this.mapSVG.on("wheel.zoom", null);
		}
	}

	/*
		On mouse hovering of links the below method is called, for highlighting nodes and links
	*/
	onMouseHover(d, data){
		this.currentLinkData = data.linkData;

		this.d3.select(d.currentTarget.parentNode).classed('active', true);
		this.d3.selectAll(`#node-${this.currentLinkData.source_id} .node-box, #node-${this.currentLinkData.target_id} .node-box`).classed('active', true);

		this.tooltipDiv
		.style("left", (d.pageX) + "px")
		.style("top", (d.pageY - 28) + "px")
		.classed('tooltip-active', true);
	}

	/*
		On mouse leave on links the below method is called, for removing the highlights and hiding the description
	*/
	onMouseOut(d, data) {
		this.tooltipDiv.classed('tooltip-active', false);
		this.d3.select(d.currentTarget.parentNode).classed('active', false);
		this.d3.selectAll(`#node-${data.linkData.source_id} .node-box, #node-${data.linkData.target_id} .node-box`).classed('active', false);
	}

	highlightAllNodes(data) {
		//Highlighting the direct path to root node excluding cyclic relations
		let isDownStream = this.currentHoverNodeStream === API_MAPPING.DOWNSTREAM_LINK_TYPE;
		let parentConnectors = isDownStream ? data.parentConnectors : data.childConnectors;
		if (parentConnectors) {
			parentConnectors.forEach((parentConnector) => {
				let nodeData = this.d3.select(`#node-${isDownStream ? parentConnector.source_id: parentConnector.target_id} .node-box`).data()[0];
				if (nodeData && (isDownStream && nodeData.y > 0 || !isDownStream && nodeData.y < 0)) {
					this.d3.selectAll(`.map-link[data-source-id='${parentConnector.source_id}'][data-target-id='${parentConnector.target_id}']`).classed('active', true);
					this.highlightAllNodes(nodeData.data);
				}else if(nodeData && nodeData.y == 0){
					this.d3.select('#node-'+nodeData.data.id+' .node-box').classed('active', true);
					this.d3.selectAll(`.map-link[data-source-id='${parentConnector.source_id}'][data-target-id='${parentConnector.target_id}']`).classed('active', true);
				}

			});
		}
	}

	//On node click opening Details Pane
	onNodeClick(){
		this.viewDetails();
	}
	/*
		Node hover interaction
	*/
	onNodeHover(d, { data }) {
		let isHover = d.type === 'mouseover',
			isFocus = d.type === 'focus',
			hoverX = d.pageX,
			hoverY = d.pageY,
			hoverBox = this.d3.select(`#node-${data.id} .node-hover-box`),
			boundingClientRect = null;

		// do not show tooltip on node drag and pan
		if(!this.isNodeDragged) {
			hoverBox.classed('node-hovered', isHover || isFocus);

			// finding the hover card position on keyboad navigation
			if(isFocus) {
				boundingClientRect = d.target.getBoundingClientRect();
				hoverX = boundingClientRect.x + 10;
				hoverY = boundingClientRect.y + 20;
			}

			// Avoid position flicker on node hover
			if(this.hoveredNodeData.resetHover || (this.hoveredNodeData.id !== data.id)) {
				this.nodeActionsDiv
					.style("left", (hoverX + 10) + "px")
					.style("top", (hoverY + 15) + "px")
			}

			this.hoveredNodeData = {...data};

			if(isHover || isFocus) {
				// Shows node-actions only to the permited assets
				this.showNodeActions = !this.hoveredNodeData.forbidden;
				cancel(this.hideNodeActions);
				this.nodeHovered = true;
				if(data.y !== 0){
					this.currentHoverNodeStream = data.y < 0 ? API_MAPPING.UPSTREAM_LINK_TYPE : API_MAPPING.DOWNSTREAM_LINK_TYPE;
					this.highlightAllNodes(data);
				}
			} else {
				// provide time for the user to move the mouse pointer inside hover card
				this.hideNodeActions = later(()  => {
					this.nodeHovered = false;
					this.hoveredNodeData.resetHover = true;
				}, 200);
				this.d3.selectAll('.node-box, .map-link').classed('active', false);

			}


		}
	}

	updateMapToCurrentNode(){
		this.showNodeActions = false;
	}



	/*
		This method reloads the api call when map level is switched, performs data manipulation and feeds the data
		to d3.
	*/
	@action
	reloadRelationshipMap() {
		//Clearing the map before re-drawing
		this.reset();
		this.d3.select('.pan-container').remove();
		this.fetchData().then(() => {
			this.contructRelationshipTree();
		});
	}

	/*
		reset action
	*/
	@action
	reset() {
		this.mapSVG.transition().duration(MAP_PROPERTIES.RESET_DURATION).call(
			this.zoom.transform,
			this.d3.zoomIdentity
		);
	}

	/*
		zoom in action
	*/
	@action
	zoomIn() {
		this.mapSVG.transition().duration(MAP_PROPERTIES.ZOOM_DURATION).call(this.zoom.scaleBy, MAP_PROPERTIES.ZOOM_IN_MULTIPLIER);
	}

	/*
		zoom out action
	*/
	@action
	zoomOut() {
		this.mapSVG.transition().duration(MAP_PROPERTIES.ZOOM_DURATION).call(this.zoom.scaleBy, MAP_PROPERTIES.ZOOM_OUT_MULTIPLIER);
	}

	@action
	mapLevelSwitch(dropdown, level) {
		dropdown.actions.close();
		this.mapLoaded = false;
		this.level = level;
		this.reloadRelationshipMap();
	}

	@action
	navigateToCurrentMap() {
		const routeMap = {
			[NODE_PROPERTIES.NODE_TYPE_ASSET] : 'assets.relationship-map.index',
			[NODE_PROPERTIES.NODE_TYPE_APPLICATION] : 'sam.relationship-map'
		}
		const nodeRouteChanged = (
			NODE_PROPERTIES.NODE_TYPE_ASSET === this.hoveredNodeData.type && this.router.currentRoute.name !== routeMap[this.hoveredNodeData.type] ||
			NODE_PROPERTIES.NODE_TYPE_APPLICATION === this.hoveredNodeData.type && this.router.currentRoute.name !== routeMap[this.hoveredNodeData.type]
		);
		if ( nodeRouteChanged && this.reloadOnRouteChange ) {
			this.router.off('routeDidChange', this, this.onRouteChange);
		}
		this.router.transitionTo(routeMap[this.hoveredNodeData.type], this.hoveredNodeData.id,).then(this.updateMapToCurrentNode.bind(this));
	}

	@action
	onRouteChange(){
		if(this.mapLoaded){
			this.reloadRelationshipMap();
		}
	}

	@action
	closeSettings(dropdown, index) {
		if(this.mapLevelChoices.length-1 === index) {
			dropdown.actions.close();
		}
	}

	@action
	openAddModal() {
		this.isAddModal = true;
		this.toggleModal = true;
		this.nodeHovered = false;
	}

	@action
	viewDetails() {
		this.toggleModal = true;
		this.nodeHovered = false;
		this.isAddModal = false;
	}

	@action
	clearMap() {
		this.toggleModal = false;
		this.mapLoaded = false;
	}

	@action
	onMapBannerAck() {
		this.localStore.set(this.qpLocalStoreKey, {map_hide_banner: true});
	}
}
