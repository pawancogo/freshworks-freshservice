import syncHistories from "../fixtures/sync-history";
import Response from "ember-cli-mirage/response";

export default function sharepointRoutes (server) {
	server.get(`/api/_/sharepoint-connectors`, (schema)=>{

		return schema.all('sharepoint-connector');
	})

	server.put(`/api/_/sharepoint-connectors/:id`, (schema)=>{
		const connectors = schema.all('sharepoint-connector');
		return new Response(200, {}, connectors[0]);
	})

	server.get(`/api/_/sharepoint-connectors/:id/sites`, (schema, request)=>{
		const sites = schema.db.sites;
		let index = Number(request.queryParams.skip_token) || 0;
		const PER_PAGE_COUNT = 30;
		let nextIndexCheck = index + PER_PAGE_COUNT;
		let fetchedSites = sites.slice(index, nextIndexCheck);
		/*
		 *The fetchedSites = []; condition changes to handle cases
		 where the fetched response does not contain sites but has a skip_token.
		 Depending on whether we are fetching public or private sites,
		 we need to fetch the next set of sites using this skip_token to continue paginatio
		*/
		if(index === PER_PAGE_COUNT){
			fetchedSites = [];
		}
		let skipToken = null;
		if(sites[nextIndexCheck]){
			skipToken = nextIndexCheck;
		}
		return {sites: fetchedSites, meta:{skip_token: skipToken}};
	})

	server.get(`/api/_/sharepoint-connectors/:id/sync-history`, (schema)=>{
		return new Response(200, {}, syncHistories);
	})
}
