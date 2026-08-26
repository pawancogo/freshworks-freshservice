import AgentsGroups from 'freshservice/mirage/fixtures/agents_groups';

function createMirageEmbedsList(embedType, embedsLength) {
	// Using an agent from the fixture as /api/_/bootstrap/agents_groups returns fixture data
	const agents = AgentsGroups.agents;
	return this.server.createList(embedType, embedsLength, { updatedBy: agents[0].id });
}

async function setEmbedModel(modelName, options = {}) {
	const { attrs = {}, traits = [] } = options;
	const modelMR = this.server.create(modelName, attrs, ...traits);
	const model = await this.store.findRecord(modelName, modelMR.id, options.store);
	this.set('model', model);
}

export {
	createMirageEmbedsList,
	setEmbedModel
}
