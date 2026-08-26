
export default function associatedCisHandler(schema, request) {
    const type = request.queryParams.association_type;
    // Example mock data for each type
    let data = [];
    if (type === 'cis') {
        data = [
            {
                "itam_cmdb_request_id": 1600002875,
                "added_by": 0,
                "created_at": "2025-12-24T14:06:44+05:30",
                "updated_at": "2025-12-24T14:06:44+05:30",
                "item_id": 18304,
                "item_name": "Marshal BT",
                "category": "Device",
                "item_user_id": null,
                "item_user_name": null,
                "item_department_id": null,
                "item_department_name": null,
                "item_location_id": null,
                "item_location_name": null
            },
            {
                "itam_cmdb_request_id": 1600002876,
                "added_by": 0,
                "created_at": "2025-12-24T14:06:54+05:30",
                "updated_at": "2025-12-24T14:06:54+05:30",
                "item_id": 3588,
                "item_name": "Marshal BT Asset Test",
                "category": "Asset",
                "item_user_id": null,
                "item_user_name": null,
                "item_department_id": null,
                "item_department_name": null,
                "item_location_id": null,
                "item_location_name": null
            }
        ];
    } else if (type === 'services') {
        data = [
            {
                "itam_cmdb_request_id": 1600002877,
                "added_by": 0,
                "created_at": "2025-12-24T14:07:44+05:30",
                "updated_at": "2025-12-24T14:07:44+05:30",
                "item_id": 20001,
                "item_name": "Business Service Alpha",
                "category": "Service",
                "item_user_id": null,
                "item_user_name": null,
                "item_department_id": null,
                "item_department_name": null,
                "item_location_id": null,
                "item_location_name": null
            }
        ];
    } else if (type === 'softwares') {
        data = [
            {
                "itam_cmdb_request_id": 1600002878,
                "added_by": 0,
                "created_at": "2025-12-24T14:08:44+05:30",
                "updated_at": "2025-12-24T14:08:44+05:30",
                "item_id": 30001,
                "item_name": "Software Asset Pro",
                "category": "Software",
                "item_user_id": null,
                "item_user_name": null,
                "item_department_id": null,
                "item_department_name": null,
                "item_location_id": null,
                "item_location_name": null
            }
        ];
    }
    return {
        data,
        meta: {
            total_count: data.length,
            per_page: 30,
            total_pages: 1
        }
    };
}
