import scenarios from './index';

// NOTE : `frontend/mirage/scenarios/default.js` will be invoked
// ONLY for DEV environment and NOT for TEST environment.
// So this can be use for API mock ups during development.
export default function(server) {

	// AMS
	scenarios['alert'](server);

	// Freddy Suggestions
	scenarios['initiatedChanges'](server);

	scenarios['communication'](server);
	//Federated - sharepoint
	// scenarios['sharepoint'](server);
	server.loadFixtures('sites');
	server.createList('site', 100);

	let site1 = server.schema.sites.first();
	let site2 = server.schema.sites.all().models[40];
	let site3 = server.schema.sites.all().models[70];
	server.create('sharepoint-connector', {
	  domain: 'suryadavinci.sharepoint.com',
	  siteIds: [site1.url, site2.url, site3.url]
	  });
	// server.createList('site', 100);
	// Story - Added aspart of Asset associate Modal story
	server.loadFixtures('nativeIntegrations');
	server.createList('asset-type', 50);
	server.createList('asset', 100);
	server.createList('suggested-cue', 10);
	server.createList('assigned-cue', 10);
	server.createList('cue-detail', 10);
}
