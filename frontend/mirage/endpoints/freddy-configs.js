import Response from "ember-cli-mirage/response";
import { CONFIG_API_PATH } from "freshservice/constants/admin/freddy-configs";
import configs from "freshservice/mirage/fixtures/freddy-configs";

const ERRORS = [
    {
        description: "Validation failed",
        errors: [{ message: "Invalid attribute", code: "invalid_value"}]
    }
];

export default function (server) {
    server.get(`/api/_/${CONFIG_API_PATH}`, ()=>{
        return { configs };
    })

    server.put(`/api/_/${CONFIG_API_PATH}`, (schema, request)=>{
                
        let requestData = JSON.parse(request.requestBody);

        for(let key in requestData){
            if(!configs.hasOwnProperty(key)){
                return new Response(400, {}, ERRORS[0]);
            }
        }

        return { configs: requestData };
    })

    // BE returns the top 3 matching articles
    server.get('/api/_/tickets/:id/freddy-solution-articles', schema => ({articles: schema.db.articles.slice(0, 3)}));
}
