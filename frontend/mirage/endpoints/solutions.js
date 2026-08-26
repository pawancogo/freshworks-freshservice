import Response from "ember-cli-mirage/response";

// App Search
import tags from "freshservice/mirage/fixtures/autocomplete-tags";
import agents from "freshservice/mirage/fixtures/autocomplete-agents";
import groups from "freshservice/mirage/fixtures/autocomplete-groups";
import departments from "freshservice/mirage/fixtures/autocomplete-departments";
import requesterGroups from "freshservice/mirage/fixtures/autocomplete-requester-groups";
import articles from "freshservice/mirage/fixtures/articles";
import categoriesAssociation from 'freshservice/mirage/fixtures/categories-association';
import { A } from '@ember/array';

//Solution article generator imports
import { GENERATE_END_POINT, RTS_MSG_END_POINT } from "freshservice/constants/solutions/article-generation";

const MOCK_DATA = {
	category: {
		name: ['500', 'malware']
	},
	folder: {
		name: ['500', 'malware']
	},
	article: {
		id: ['7', '4', '24', '25', '5'],
		title: ['malware', 'invalid folder'],
		folder_id: [7, '2'],
		sortBy: 'views',
		sortValue: 100,
		defaultApprovalMember: 1
	},
	wsProgress: {
		percentage_completed: 60,
		current_workspace_id: 2
	}
};

const ERRORS = [
	{
		description: "Validation failed",
		errors: [{ field: "name", message: "should be unique", code: "duplicate_value" }]
	},
	{
		description: "Validation failed",
		errors: [{ field: "approval_settings", message: "Invalid approver id's provided.", code: "invalid_value" }]
	},
	{
		description: "Validation failed",
		errors: [{ field: "folder", message: "No access to folder", code: "no_access", status: "403" }]
	},
	{
		code: "credentials_required",
		message: "Credentials Required",
	},
	{
		description: "Something went wrong",
		errors: [{ message: "Internal Server Error", status: "500" }],
	}
];

const SA_GEN={
	ERRORS: {
		missingFields: {
			code: 'missing_mandatory_fields',
			message: 'Mandatory fields are required',
		},
		mockError: {
			code: 'mock_error',
			message: 'mock error to verify error scenario in ui'
		},
		internalError:{
			code: '500',
			message: 'internal error'
		}
	},
	MANDATORY_FIELDS: ['target_lang', 'topic', 'context'],
	RESPONSE:{
		success: {
			"message": '{"generated_text":"## 1. Understanding the Purpose of a Leave Policy\\n\\n\\t\\t\\t- A comprehensive leave policy.\\n\\t\\t\\t**SOME BOLD _AND ITALICS_**\\n\\n\\t\\t\\t[and a link](google.com)"}'
		},
		successWithDiv:{
			"message":'{"generated_text": "<article start> <div>Test article</div>"}'
		},
		errorCode:{
			"message":'{"error":{"code":"ood"}}'
		},
		errorMessage:{
			"message":'{"error": {"message": "something went wrong"}}'
		},
		errorInGeneratedText:{
			"message": '{"generated_text": "ood"}'
		},
		parseError:{
			"message": '{"gen_text":""}'
		},
		missingMessage:{
			"message": null
		}
	}
}

export default function (server) {
	server.get("/search/autocomplete/tags", () => ({ results: tags.tags }));

	server.get("/search/autocomplete/agent_groups", () => ({
		results: groups.groups,
	}))

	server.get("/search/autocomplete/agents", () => ({ results: agents.agents }));

	server.get("/search/autocomplete/departments", () => ({
		results: departments.departments,
	}));

	server.get("/api/_/groups/autocomplete", () => ({ groups: groups.groups }));

	server.get("/api/_/requester_groups/autocomplete", () => ({
		requester_groups: requesterGroups.requesterGroups,
	}));

	server.get("/api/_/search/solutions.json", (schema, request) => {
		return { results: schema.articles.where({ title: request.queryParams.term }).models };
	});

	// KBase (Solutions) - Category
	server.get("/api/_/solutions/categories", (schema, request) => {
		if(request.queryParams.associate_workspace) {
			return { categories: categoriesAssociation.categoriesWithWorkspace };
		}
		return { categories: schema.categories.all().models };
	});

	server.get("/api/_/solutions/folders/:id/parent-path", (schema, request) => {
		let parentFolders = [], parent_id;
		let folder  = schema.folders.find(request.params.id);
		parentFolders.unshift(folder.toJSON());
		parent_id = folder.parent_id;

		while(parent_id){
			folder = schema.folders.find(parent_id);
			parentFolders.unshift(folder.toJSON());
			parent_id = folder.parent_id;
		}
		return  { folders: parentFolders };
	});

	server.post("/api/_/solutions/categories", (schema, request) => {
		let category = JSON.parse(request.requestBody);

		// throw error if trying to create duplicate category
		if (schema.categories.where({ name: category.name }).length) return new Response(409, {}, ERRORS[0]);

		// simulation for 500 error
		if (category.name === MOCK_DATA.category.name[0]) return new Response(500, {}, {});

		return schema.create("category", category);
	});

	server.put("/api/_/solutions/categories/reorder", async (schema, request) => {
		let data = JSON.parse(request.requestBody);
		let categories = schema.categories.all().models;

		categories.forEach((category) => {
			let id = category.id;
			if (id in data.reorderlist) {
				category.update({ position: data.reorderlist[id] });
			}
		});

		return new Response(204, {}, {});
	});

	server.put("/api/_/solutions/categories/:id", async (schema, request) => {
		const category = schema.categories.find(request.params.id);
		category.update(JSON.parse(request.requestBody));
		return category;
	});

	server.get("/api/_/solutions/categories/:id", (schema, request) => {
		const category = schema.categories.find(request.params.id);
		return { category };
	});

	server.delete("/api/_/solutions/categories/:id", (schema, request) => {
		const category = schema.categories.find(request.params.id);

		// simulation for 500 error
		if (category.name === MOCK_DATA.category.name[1]) return new Response(500, {}, {});

		category.destroy();
		return new Response(204, {}, {});
	});

	// KBase (Solutions) - Folder
	server.get("/api/_/solutions/folders/autocomplete", (schema, request) => {
		let folders = schema.db.folders.where({ name: request.queryParams.q });
		folders = folders.map(function(folder) {
			let workspace = A(schema.db.workspaces).findBy('id', folder.workspace_id.toString());
			//Changing workspace id string to int
			workspace.id = folder.workspace_id;
			return { id: folder.id, name: folder.name, workspace: workspace }
		});
		return { folders };
	});

	server.get("/search/solutions", (schema, request) => {
		let updatedArticles = articles.filter(article => article.title.includes(request.queryParams.term));
		return { results: updatedArticles, total_entries: updatedArticles.length };
	});

	server.get("/api/_/solutions/folders", (schema, request) => {
		let folders;
		const { category_id, parent_id } = request.queryParams;

		//This is for handling pagination request as per the page limt
		const params = request.queryParams;
		const limit = +params.per_page || 30;
		const minIndex = (+params.page - 1) * limit;
		const maxIndex = +params.page * limit;

		//Filter all folders with given category id
		if(category_id) {
			folders = schema.folders.where({ category_id }).models;
		}

		//Filter all folders with given parent_id from the categorised folders
		folders = folders?.filter(folder => {
			return parent_id ? (parseInt(parent_id) === folder.parent_id) : !folder.parent_id;
		});

		if (!folders) {
			folders = schema.folders.all().models;
		}

		const meta = {
			count: folders.length,
			per_page: +params.per_page || 30
		};
		if(params.page) {
			folders = folders.slice(minIndex, maxIndex);
			meta.page = +params.page
		}
		return { folders, meta };
	});

	server.delete("/api/_/solutions/folders/:id", (schema, request) => {
		const folder = schema.folders.find(request.params.id);

		// simulation for 500 error
		if (folder.name === MOCK_DATA.folder.name[1]) return new Response(500, {}, {});

		//Remove deleted folderId in the category schema
		let category = schema.db.categories.find(folder.category_id);
		if(category.folderIds) {
			let folderIds = category.folderIds.filter(item => item !== parseInt(request.params.id));
			schema.db.categories.update(folder.category_id, { folderIds });
		}

		folder.destroy();
		return new Response(204, {}, {});
	});

	server.post("/api/_/solutions/folders", (schema, request) => {
		let folder = JSON.parse(request.requestBody);

		// throw error if trying to create duplicate folder
		if (schema.folders.where({ name: folder.name }).length) return new Response(409, {}, ERRORS[0]);

		if (folder.name === MOCK_DATA.folder.name[0]) return new Response(500, {}, {});

		if ("approval_settings" in folder) {
			let isValid = true;

			let agents = schema.agents.where({
				id: folder.approval_settings.approver_ids,
			}).models;

			agents.map(agent => {
				if (!agent.scopes.includes("all_solutions")) {
					isValid = false;
				}
			});

			if (!isValid) return new Response(400, {}, ERRORS[1]);
		}

		let newFolder = schema.create("folder", folder);

		if ("approval_settings" in folder) {
			newFolder.attrs.approval_settings.approver_ids = folder.approval_settings.approver_ids.map((id) => {
				let agent = schema.agents.find(id);
				return { id: agent.id, name: agent.value };
			});
		}

		return newFolder;
	});

	server.get("/api/_/solutions/folders/:id", (schema, request) => {
		return { folder: schema.folders.find(request.params.id) };
	});

	server.put("/api/_/solutions/folders/:id", (schema, request) => {
		const folder = schema.folders.find(request.params.id);
		folder.update(JSON.parse(request.requestBody));
		return folder;
	});

	server.put("/api/_/solutions/folders/reorder", (schema, request) => {
		let data = JSON.parse(request.requestBody);
		let category = schema.categories.find(data.category_id);
		let folders = category.folders;

		folders.models.forEach((folder) => {
			let id = folder.id;
			if (id in data.reorderlist) {
				folder.update({ position: data.reorderlist[id] });
			}
		});
		return new Response(204, {}, {});
	});

	// KBase (Solutions) - Article
	server.get("/api/_/solutions/articles", (schema, request) => {
		// must use .query instead of .all, as we have multiple entitites acting upon the collection
		const limit = 30;
		const params = request.queryParams;
		const minIndex = (+params.page - 1) * limit;
		const maxIndex = +params.page * limit;

		let articles;
		let allArticles;

		// Articles for selected category/folder/all articles tab
		if ("category_id" in params) {
			allArticles = schema.articles.where({ category_id: params.category_id }).models;
		} else if ("folder_id" in params) {
			allArticles = schema.articles.where({ folder_id: params.folder_id }).models;
		} else {
			// All articles based on status
			if ("status" in params) {
				allArticles = schema.articles.where({ status: params.status }).models;
			} else {
				allArticles = schema.articles.all().models;
			}
		}

		if ("sort_by" in params) {
			const key = MOCK_DATA.article.sortBy;

			if (params.dir === "desc")
				articles = allArticles.sort((a, b) => (a[key] > b[key] ? -1 : 1));
			if (params.dir === "asc")
				articles = allArticles.sort((a, b) => (a[key] > b[key] ? 1 : -1));
		} else {
			articles = allArticles;
		}

		// filter approvals assigned to current stubbed user
		if ("filter" in params && params.filter === "assigned_approvals") {
			// assuming current user as 1 if no member_id is sent
			let approvals = schema.approvals.where({
				member_id: params.member_id || MOCK_DATA.article.defaultApprovalMember,
			});

			articles = allArticles.filter((article) => "approval_ids" in article);

			articles.forEach((article) => {
				article.attrs.approvals = approvals.filter(approval => approval.article_id === +article.id).models;
			});
		}

		// show articles based on sortBy key and sortValue
		if ("filter" in params && params.filter === "insights") {
			articles = allArticles.filter((article) => article[MOCK_DATA.article.sortBy] < MOCK_DATA.article.sortValue);
		}

		articles = articles.slice(minIndex, maxIndex);

		const meta = {
			count: allArticles.length,
			page: +params.page,
			per_page: +params.per_page || 30,
			managed_by: articles.map((article) => article.id),
		};

		return { articles, meta };
	});

	server.get('/api/_/solutions/entities', (schema, request) => {
		// must use .query instead of .all, as we have multiple entitites acting upon the collection
		const params = request.queryParams;
		const limit = (+params.per_page) || 30;
		const pageNo = (+params.page) || 1;
		const minIndex = (pageNo - 1) * limit;
		const maxIndex = pageNo * limit;

		let articles;
		let entities, allEntities;

		const allArticles = schema.articles.where({ folder_id: params.folder_id }).models;
		const allFolders = schema.folders.where({ parent_id: params.folder_id }).models;

		if ("sort_by" in params) {
			const key = MOCK_DATA.article.sortBy;

			if (params.dir === "desc")
				articles = allArticles.sort((a, b) => (a[key] > b[key] ? -1 : 1));
			if (params.dir === "asc")
				articles = allArticles.sort((a, b) => (a[key] > b[key] ? 1 : -1));

				allEntities = articles.concat(allFolders);
		} else {
			articles = allArticles;
			allEntities = allFolders.concat(allArticles);
		}

		entities = allEntities
								.slice(minIndex, maxIndex)
								.map(entity => ({...entity.toJSON(), type: entity.modelName}));

		const meta = {
			count: allEntities.length,
			page: pageNo,
			per_page: +params.per_page || 30,
			managed_by: articles.map((article) => article.id),
			articles_count: allArticles.length,
			folders_count: allFolders.length
		};

		return { entities, meta };
	});

	server.post("/api/_/solutions/articles", (schema, request) => {
		const articleData = JSON.parse(request.requestBody);
		const article = schema.create("article", { ...articleData, approval_status: null });

		// simulate failure for 500
		if (article.title === MOCK_DATA.article.title[0]) return new Response(500, {}, {});

		// simulate failure for 403 => invalid approvers
		if (article.folder_id === MOCK_DATA.article.folder_id[0] && article.title === MOCK_DATA.article.title[1]) {
			return new Response(403, {}, ERRORS[2]);
		}

		if (article.user_id) {
			let author = schema.agents.find(article.user_id);
			if (author) {
				article.attrs.author = { id: +author.id, name: author.value };
			}
		}

		let folder = schema.folders.find(article.folder_id);
		article.attrs.folder_name = folder.name;

		let category = schema.categories.find(folder.category_id);
		article.attrs.category_name = category.name;

		return article;
	});

	server.patch("/api/_/solutions/articles/reorder", (schema, request) => {
		let data = JSON.parse(request.requestBody);

		// simulate failure for 500
		if (data.folder_id === MOCK_DATA.article.folder_id[1]) return new Response(500, {}, {});

		let articles = schema.articles.where({ folder_id: data.folder_id }).models;

		articles.forEach((article) => {
			let id = article.id;
			if (id in data.reorderlist) {
				article.update({ position: data.reorderlist[id] });
			}
		});

		return new Response(204, {}, {});
	});

	server.put("/api/_/solutions/articles/:id/send_for_approval", (schema, request) => {
		let article = schema.articles.find(request.params.id);
		let folder = schema.folders.find(article.folder_id);
		let approvals = folder.approval_settings.approver_ids;

		// simulate failure for 409 => when user tries to send for approval
		if (request.params.id === MOCK_DATA.article.id[0]) return new Response(409, {}, ERRORS[3]);

		if (article.approval_status === null && article.approvals.length === 0) {
			approvals.forEach((member) => {
				let approval = schema.approvals.create({
					member_id: member.id,
					user_id: member.id,
					approval_status: { id: 0, name: "requested" },
					member_name: member.name,
					delegatee: null,
					latest_remark: "",
				});

				article.approvals.add(approval);
			});
		} else {
			article.approvalIds.forEach((id) => {
				article.approvals.update({
					id,
					approval_status: { id: 0, name: "requested" },
					latest_remark: null,
				});
			});
		}

		article.update({ approval_status: 0 });
		article.attrs.approvals = article.approvals.models;
		return article;
	});

	server.patch("/api/_/solutions/articles/:id/approvals/:approval_id/approve_and_publish", (schema, request) => {
		const article = schema.articles.find(request.params.id);
		// const approvalData = JSON.parse(request.requestBody);

		article.approvals.update({
			id: request.params.approval_id,
			approval_status: { id: 1, name: "approved" },
			latest_remark: null,
		});

		article.update({ approval_status: 1, status: 2 });

		return new Response(204, {}, {});
	});

	server.put("/api/_/solutions/articles/:id/approvals/:approval_id", (schema, request) => {
		const article = schema.articles.find(request.params.id);
		const approvalData = JSON.parse(request.requestBody);

		if (approvalData.approval_status === 2) {
			article.approvals.update({
				id: request.params.approval_id,
				approval_status: { id: 2, name: "rejected" },
				latest_remark: approvalData.remark,
			});
		}

		if (approvalData.approval_status === 1) {
			let approval = schema.approvals.find(request.params.approval_id);

			// already approved
			if (approval.approval_status && approval.approval_status.id === 1) {
				return new Response(500, {}, {});
			} else {
				article.approvals.update({
					id: request.params.approval_id,
					approval_status: { id: 1, name: "approved" },
					latest_remark: null,
				});
			}
		}

		article.update({ approval_status: approvalData.approval_status });

		return new Response(204, {}, {});
	});

	server.put("/api/_/solutions/articles/:id", (schema, request) => {
		const article = schema.articles.find(request.params.id);

		const data = JSON.parse(request.requestBody);

		// simulate failure for 500 => when trying to publish article (without approval)
		if (article.id === MOCK_DATA.article.id[1]) return new Response(500, {}, {});

		article.update({ ...data, approval_status: null });

		// This for loop for up to date any child Articles
			if(article.translations) {
				article.outdated = false;
				article.translations.forEach(translation => {
					if (translation[article.language]) {
						translation[article.language].outdated = false;
					}
				});
			}
		return article;
	});

	// change all child articles to outdated
	server.put("/api/_/solutions/articles/:id/outdate_child_articles", (schema, request) => {
		const article = schema.articles.find(request.params.id);
		 // Iterate through the translations and update the 'outdated' property
		 article.translations.forEach((translation) => {
			for (const key in translation) {
				if (translation[key]) {
					translation[key].outdated = true;
				}
			}
		});
		return article;
	});

	server.put("/api/_/solutions/articles/:id/reset_ratings", (schema, request) => {
		const article = schema.articles.find(request.params.id);
		article.update({
			thumbs_down: 0,
			thumbs_up: 0,
			views: 0,
			inserted_into_tickets: 0,
		});
		return article;
	});

	server.put("/api/_/solutions/articles/bulk_update_author", (schema, request) => {
		const data = JSON.parse(request.requestBody);
		data.ids.forEach((id) => {
			let article = schema.articles.find(id);
			article.update({ user_id: +data.user_id });
		});

		// simulate failure for 500 => when 10 articles are updated
		if (data.ids.length === 10) {
			return new Response(500, {}, {});
		}

		// simulate partial failure => when 15 articles are updated
		if (data.ids.length === 15) {
			return new Response(200, {}, {
				success: "partial",
				unprivileged_count: 0,
				failed_count: 0,
				success_count: 0,
			});
		}

		// simulate failure for 500 => when stubbed user has no permission
		if (data.ids.length === 5) {
			return new Response(500, {}, {
				description: "No Permission",
				code: "no_publish_solution_privilege",
			});
		}

		// simulate partial success => when 30 articles are updated
		if (data.ids.length === 30) {
			return new Response(200, {}, {
				success: "partial",
				unprivileged_count: 5,
				failed_count: 5,
				success_count: 20,
			});
		}

		return new Response(200, {}, { success: true });
	});

	server.put("/api/_/solutions/articles/bulk_update_status", (schema, request) => {
		const data = JSON.parse(request.requestBody);
		data.ids.forEach((id) => {
			let article = schema.articles.find(id);
			article.update({ status: +data.status });
		});

		// simulate failure for 500 => when 10 articles are updated
		if (data.ids.length === 10) {
			return new Response(500, {}, {});
		}

		// simulate partial failure => when 15 articles are updated
		if (data.ids.length === 15) {
			return new Response(200, {}, {
				success: "partial",
				unprivileged_count: 0,
				failed_count: 0,
				success_count: 0,
			});
		}

		// simulate partial success => when 30 articles are updated
		if (data.ids.length === 30) {
			return new Response(206, {}, {
				success: "partial",
				unprivileged_count: 5,
				failed_count: 5,
				success_count: 20,
			});
		}

		return new Response(206, {}, { success: true });
	});

	server.put("/api/_/solutions/articles/bulk_update_folder", (schema, request) => {
		const data = JSON.parse(request.requestBody);
		data.ids.forEach((id) => {
			let article = schema.articles.find(id);
			article.update({ folder_id: +data.folder_id });
		});

		// simulate failure for 500 => when 10 articles are updated
		if (data.ids.length === 10) {
			return new Response(500, {}, {});
		}

		// simulate partial failure => when 15 articles are updated
		if (data.ids.length === 15) {
			return new Response(200, {}, {
				success: "partial",
				unprivileged_count: 0,
				failed_count: 0,
				success_count: 0,
			});
		}

		// simulate partial success => when 30 articles are updated
		if (data.ids.length === 30) {
			return new Response(200, {}, {
				success: "partial",
				unprivileged_count: 5,
				failed_count: 5,
				success_count: 20,
			});
		}

		return new Response(200, {}, { success: true });
	});

	server.delete("/api/_/solutions/articles/bulk_delete", (schema, request) => {
		const data = request.queryParams.ids.split(",");

		data.forEach((id) => {
			let article = schema.articles.find(id);
			article.destroy();
		});

		// simulate failure for 500 => when 10 articles are updated
		if (data.length === 10) {
			return new Response(500, {}, {});
		}

		// simulate partial failure => when 15 articles are updated
		if (data.length === 15) {
			return new Response(200, {}, {
				success: "partial",
				unprivileged_count: 0,
				failed_count: 0,
				success_count: 0,
			});
		}

		// simulate partial success => when 30 articles are updated
		if (data.length === 30) {
			return new Response(200, {}, {
				success: "partial",
				success_count: 20,
			});
		}

		return new Response(200, {}, { success: true });
	});

	server.get("/api/_/solutions/articles/:id", (schema, request) => {
		let article = schema.articles.find(request.params.id);

		if ("approval_ids" in article && article.approval_ids.length) {
			article.attrs.approvals = schema.approvals.where({ article_id: article.id }).models;
		}

		// simulate for 500, when article with mock id is hit
		if (request.params.id === MOCK_DATA.article.id[2]) return new Response(500, {}, ERRORS[4]);
		// simulate for 409, when article with mock id is hit
		if (request.params.id === MOCK_DATA.article.id[3]) return new Response(409, {}, {});

		return { article: article.reload() };
	});

	server.delete("/api/_/solutions/articles/:id", (schema, request) => {
		const article = schema.articles.find(request.params.id);

		// simulate for 500, when article with mock id or name is hit
		if (article.name === MOCK_DATA.article.title[0] || article.id === MOCK_DATA.article.id[4]) return new Response(500, {}, {});

		article.destroy();
		return new Response(204, {}, {});
	});

	server.post("/api/_/solutions/articles/clone", () => {
		return new Response(204);
	});

	// currently used only for storybook - as we can't mock s3 upload we return the image back in base64 format here
	server.post("/api/_/solutions/inline_images", async (schema, request) => {
		let file = request.requestBody.get('file');
		const reader = new FileReader();

		let base64File = await new Promise(resolve => {
			reader.addEventListener("load", () => resolve(reader.result), false);
			reader.readAsDataURL(file);
		});

		return { link: base64File };
	});

	// used to fetching data related to WS guide progress banner shown across module-solution pages
	server.get("/api/_/admin/getting-started/progress", () => {
		return MOCK_DATA.wsProgress;
	});

	//Solution Article Generation
	server.post(`/api/_/${GENERATE_END_POINT}`, (schema, request)=>{
		const requestData = JSON.parse(request.requestBody);

		for(let field of SA_GEN.MANDATORY_FIELDS){
			if(!Object.hasOwn(requestData, field)){
				return new Response(400, {}, SA_GEN.ERRORS.missingFields);
			}
		}

		if(requestData.topic==='mock-error'){
			return new Response(400, {}, SA_GEN.ERRORS.mockError);
		}

		return { status: 200 };
	})

	server.get(`/api/_/${RTS_MSG_END_POINT}`, (schema, request)=>{
		const messageId = request.queryParams?.id;

		if(messageId==='internalError'){
			return new Response(500, {}, SA_GEN.ERRORS.internalError)
		}

		return new Response(200, {}, SA_GEN.RESPONSE[messageId]);

	});


	/********** VERSIONS API MOCK **********/
	server.get('/api/_/solutions/articles/:id/versions', (schema, request) => {
		// Pagination Meta
		const perPage = parseInt(request.queryParams.per_page) || 30;
		const page = parseInt(request.queryParams.page) || 1;

		// Realationship Data
		const article = schema.articles.find(request.params.id);

		// Actual Model List
		const versions = server.createList('articleVersion', perPage, { article_id: article.id, updated_by: article.user_id });
		versions.sort((a,b) => new Date(b.created_at) - new Date(a.created_at));


		const meta = { current_page: page, per_page: perPage, total_pages: article.id * 30 / perPage, total_entries: article.id * 30 };
		return { article_versions: versions, meta };
	});

	server.get('/api/_/solutions/articles/versions/:id', (schema, request) => {
		const article_version = schema.articleVersions.find(request.params.id) || server.create('articleVersion', { article_id: 37 });
		return { article_version };
	});

	server.put('/api/_/solutions/articles/versions/:id', (schema, request) => {
		const articleVersion = schema.articleVersions.find(request.params.id);

		try {
			const requestBody = JSON.parse(request.requestBody);
			for(let k in requestBody) {
				articleVersion.update({ [k]: requestBody[k] });
			}
		}
		catch(e) {
			console.log(e);
		}

		return { ...articleVersion.toJSON() };
	});
}
