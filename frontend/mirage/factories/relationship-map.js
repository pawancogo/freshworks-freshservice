import {
	Factory
} from 'ember-cli-mirage';
import faker from "faker";

const DOWNSTREAM_LINK_TYPE = 'down';
const UPSTREAM_LINK_TYPE = 'up';

const NODE_TYPES = ['asset', 'agent', 'requester', 'department'];

const UPSTREAM_REL_TYPES = ['used by', 'receives data from', 'runs', 'connected to'];

const DOWNSTREAM_REL_TYPES = ['depends on', 'uses', 'runs on', 'sends data to'];

const ASSET_TYPE_NAMES = ['services', 'cloud', 'hardware', 'consumable'];

const ASSET_TYPE_REF_MAP = {
	'services': 105000000000000,
	'cloud': 110000000000000,
	'hardware': 115000000000000,
	'consumable': 125000000000000
};

export default Factory.extend({

	nodes() {
		let iteratorCount = Math.floor(this.nodeCount / 2),
			rootNodeIndex = null,
			swap = x => x,
			nodeArray = [];

		// for constant outputs from faker
		faker.seed(1);

		for (let i = iteratorCount; i >= iteratorCount * -1; --i) {
			let asset_type_name = faker.random.arrayElement(ASSET_TYPE_NAMES);
			nodeArray.push({
				id: i,
				type: faker.random.arrayElement(NODE_TYPES),
				name: faker.random.word(),
				asset_type_ref_id: ASSET_TYPE_REF_MAP[asset_type_name],
				asset_type_name: asset_type_name,
				open_incidents_count: i*50
			});
		}

		rootNodeIndex = nodeArray.findIndex((node) => node.id == 0);
		nodeArray[0] = swap(nodeArray[rootNodeIndex], nodeArray[rootNodeIndex] = nodeArray[0]);

		return nodeArray;
	},

	edges() {
		let iteratorCount = Math.floor(this.nodeCount / 2),
			currentInd = 0,
			linkArray = [],
			childIdMax;

		for (let i = 0; i <= iteratorCount; ++i) {
			childIdMax = currentInd + this.childCount;

			for (let j = currentInd + 1; j < childIdMax && j <= iteratorCount; ++j) {
				// downstream links
				linkArray.push({
					source_id: i,
					target_id: j,
					relationship_id: i,
					relationship_name: faker.random.arrayElement(DOWNSTREAM_REL_TYPES),
					stream: DOWNSTREAM_LINK_TYPE
				});

				// upstream links
				linkArray.push({
					source_id: -j,
					target_id: -i,
					relationship_id: i,
					relationship_name: faker.random.arrayElement(UPSTREAM_REL_TYPES),
					stream: UPSTREAM_LINK_TYPE
				});

				currentInd = j;
			}
		}

		if (this.cicular) {
			linkArray.push({
				source_id: this.childCount + 1,
				target_id: 0,
				relationship_name: 'Depends on',
				stream: DOWNSTREAM_LINK_TYPE
			});
		}

		return linkArray;
	},

	meta() {
		return {};
	}

});
