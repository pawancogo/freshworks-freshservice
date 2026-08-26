import Response from 'ember-cli-mirage/response';

export default function BusinessObjectsRoutes(server) {
    server.loadFixtures('business-objects');
    server.loadFixtures('business-object-records');

    server.get('/api/_/custom_objects/:id', (schema, request) => {
        return {
            business_object: schema.db.businessObjects.filter((elem) => elem.id === request.params.id)[0],
        }
    });

    server.put('/api/_/custom_objects/:id', () => {
        return null;
    });

    server.delete('/api/_/custom_objects/:id', () => {
        return new Response(204);
    });

    server.get('/api/_/custom_objects', (schema, request) => {
        const response = {
            businessObjects: schema.db.businessObjects,
            meta: {
                count: schema.db.businessObjects.length,
                downgrade_banner: false
            }
        }

        if (server.isGlobalCOEnabled) {
            response.meta.total_global_bo_entries = schema.db.businessObjects.length;
        }

        const page = +request.queryParams.page;
        const per_page = +request.queryParams.per_page;

        if (!page || !per_page) {
            return response;
        }

        const startIndex = (page - 1) * per_page;
        const endIndex = startIndex + per_page;

        response.businessObjects = schema.db.businessObjects.slice(startIndex, endIndex);
        return response;
    });

    server.post('/api/_/custom_objects', (schema, request) => {
        const body = JSON.parse(request.requestBody);
        return {
            business_objects: {
                ...body,
                id: new Date().getTime(),
            }
        }
    });

    server.get('/api/_/custom_objects/:id/show_records', (schema) => {
        return {
            records: schema.db.businessObjectRecords,
            total_records: schema.db.businessObjectRecords.length,
        }
    });

    server.post('/api/_/custom_objects/:id/export_object_records', () => ({ status: "Success" }));

    server.get('/api/_/custom_objects/1000000179/show_import', () => ({
        "success": true,
        "import_running": false,
        "import_status": {
            "total": 0,
            "created": 0,
            "updated": 0,
            "failed": 0,
            "user": null,
            "started_at": null
        }
    }));

    server.get("/api/_/search/autocomplete/itil_agents.json", () => ({
            "results": [{
                    "id": 1001,
                    "details": "FS <fs@freshworks.com>",
                    "value": "FS (Me)",
                    "email": "fs1@freshworks.com",
                    "helpdesk_agent": true,
                    "agent_id": 10000547
            }]
    }));
}
