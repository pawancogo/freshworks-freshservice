import languages from "freshservice/mirage/fixtures/languages";

export default function (server) {
    server.get('/api/_/languages', (schema, request)=>{
        if(request.queryParams.supported){
            return { languages };
        }
        return {languages: languages.filter(language=>language.primary)};
    })
}
