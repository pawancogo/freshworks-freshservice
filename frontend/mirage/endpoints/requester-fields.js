
import REQUESTER_FIELDS from "freshservice/mirage/fixtures/requester_fields";

export default function requesterFields(server) {

    server.get("/api/_/requester_fields", () => {
        const requester_fields = REQUESTER_FIELDS;
        return requester_fields;
    });
}