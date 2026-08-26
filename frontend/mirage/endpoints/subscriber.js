import Response from "ember-cli-mirage/response";
/**
 * 
 * @param {number} page --> Current page to list
 * @param {number} count --> Total number of subscribers
 * @param {number} perPage --> Per page 30 subscribers shown
 * @returns list api meta object
 */
const metaObject = (page, count, perPage) => {
    const last = (page / perPage) + 1;
    return {
        "current": page,
        "next": page < last ? page + 1 : null,
        "prev": page >= 1 ? page - 1 : null,
        "last": last,
        "total_count": count
    }
};

export default function subscriberRoutes(server) {
    // Get all mock api for subscribers. Uses mirage for populating subscriber data for ember tests.
    server.get('/api/_/status/pages/:id/subscribers', (schema, request) => {
        let { page, filter, order_type, per_page } = request.queryParams, filterObj;
        const count = schema.db.subscribers?.length;
        const startIndex = (+page - 1) * per_page;

        // Filter object is formed if its present in query params
        if(filter) {
            filterObj = JSON.parse(filter);
        }

        // Check whether filter is applied with condition (verified = true) to fetch all active subscribers
        if(filterObj?.length && filterObj[0]?.condition == 'verified' && filterObj[0]?.value == true) {
            const activeSubscriberResults = {
                subscribers: [...schema.db.subscribers.filter((sub) => sub.verified == true)],
                meta: metaObject(+page, count, per_page)
            }
            return activeSubscriberResults;
        }

        // Check whether filter is applied with condition (verified = false) to fetch all unverified subscribers
        if(filterObj?.length && filterObj[0]?.condition == 'verified' && filterObj[0]?.value == false) {
            const unverifiedSubscribersList = {
                subscribers: [...schema.db.subscribers.filter((sub) => sub.verified == false)],
                meta: metaObject(+page, count, per_page)
            }
            return unverifiedSubscribersList;
        }

        // Check whether sorting is applied in ascending order with by default order by email field
        if(order_type == 'asc') {
            const ascCloneSortList = {
                subscribers: schema.db.subscribers,
                meta: metaObject(+page, count, per_page)
            };
            ascCloneSortList.subscribers.sort((a, b) => a.email.localeCompare(b.email));
            return ascCloneSortList;
        }

        // Check whether sorting is applied in descending order with by default order by email field
        if(order_type == 'desc') {
            const descCloneSortList = {
                subscribers: schema.db.subscribers,
                meta: metaObject(+page, count, per_page)
            };
            descCloneSortList.subscribers.sort((a, b) => a.email.localeCompare(b.email)).reverse();
            return descCloneSortList;
        }

        const metaObj = metaObject(+page, count, per_page);

        if(server.isRawCountLimit) {
            metaObj.raw_total_count = 30;
            metaObj.max_limit = 20;
        }

        // Returns the list of subscribers with given page and per page values
        return {
            subscribers: schema.db.subscribers.slice(startIndex, startIndex + per_page),
            meta: metaObj
        }
    });

    server.post('/api/_/status/pages/:id/subscribers/import', () => {
        if(server.internalServerError) {
            return new Response(400, {}, { errors: "subscribers_import_in_progress" });
        }
        if(server.invalidFileType) {
            return new Response(402, {}, { errors: "invalid_csv_file" });
        }
        if(server.limitReached) {
            return new Response(402, {}, { errors: "subscribers_limit_reached" });
        }
        return new Response(202, {}, {});
    });
}