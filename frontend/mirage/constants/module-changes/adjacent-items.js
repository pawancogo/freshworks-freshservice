const adjacentItemslocalStorage = {
	resourceList: [1,2,3,4],
	workspaceId: 1,
	page: 1,
	hasNextPage: false
};

let adjacentItemslocalStorageWithOneItem = {
	resourceList: [1],
	workspaceId: 1,
	page: 1,
	hasNextPage: false
};

let adjacentItemslocalStorageWithNextPage = {
	resourceList: [1, 2],
	workspaceId: 1,
	page: 1,
	hasNextPage: true
};

let adjacentItemslocalStorageWithPrevPage = {
	resourceList: [3, 4],
	workspaceId: 1,
	page: 2,
	hasNextPage: false
};

let nextPageResp = {
	changes: [ { display_id: 3 }, { display_id: 4 } ],
	meta: {
		has_next: false, 
		offset: 2
	}
};

let prevPageResp = {
	changes: [ { display_id: 1 }, { display_id: 2 } ],
	meta: {
		has_next: true,
		offset: 0
	}
};

let emptyPage = {
	changes: [],
	meta: {
		has_next: false,
		offset: 0
	}
}

export {
	adjacentItemslocalStorage,
	adjacentItemslocalStorageWithOneItem,
	adjacentItemslocalStorageWithNextPage,
	adjacentItemslocalStorageWithPrevPage,
	nextPageResp,
	prevPageResp,
	emptyPage
}
