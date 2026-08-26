const TFS_ARTICLE_LINK = 'https://support.freshservice.com/en/support/solutions/articles/240431-automatically-categorize-tickets-with-field-suggester';

const API_URLS = {
	TOGGLE_FIELD_URL: 'ticket_field_suggester/change_field_status',
	FETCH_FIELDS_URL: 'ticket_field_suggester/fetch_fields'
};

const FIELD_LEVEL = {
	TWO: 2,
	THREE: 3
}

const TRAINING_STATUS = {
	COMPLETED: 'completed',
	IN_PROGRESS: 'in_progress',
	FAILED: 'failed'
}

const TFS_V2_FLAG = 'mee_tfs_v2_ui_erm';
const TFS_CUSTOM_FIELDS_FLAG = 'mee_tfs_custom_fields';

const CATEGORY_FIELDS = {
	CATEGORY: 'category',
	SUB_CATEGORY: 'sub_category',
	ITEM_CATEGORY: 'item_category'
}

const TFS_FIELDS ={
    group_id: "fs.common.group",
    category: "fs.common.category",
    sub_category: "fs.common.sub_category",
    item_category: "fs.common.item",
    urgency: "fs.common.urgency",
    priority: "fs.common.priority",
    impact: "fs.tickets.assets.impact"
}

export { API_URLS, TFS_FIELDS, FIELD_LEVEL, TRAINING_STATUS, TFS_ARTICLE_LINK, TFS_V2_FLAG, TFS_CUSTOM_FIELDS_FLAG, CATEGORY_FIELDS };
