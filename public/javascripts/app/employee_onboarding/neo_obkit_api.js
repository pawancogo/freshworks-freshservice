function createObkitApiLayer() {
    this.prefix = "/api/_";
    this.kitUrl = "/employee_onboarding/kits/";
    this.searchCatalogUrl = '/api/_/employee_onboarding/catalog_items';
    this.lookupSearchUrl = '/lookup_choices';
    this.actorListUrl = '/employee_onboarding/actors';
    this.locationUrl = '/api/_/locations/search';
    this.catalogItemFields = '/employee_onboarding/catalog_item_fields';

    this.getAllKits = function (page,per_page) {
        per_page = per_page || 30;
        page = page || 1;
        return this.callApi('GET', this.kitUrl, {per_page:per_page,page:page});
    };

    this.getKit = function ( id ) {
        return this.callApi('GET', this.kitUrl + id);
    };

    this.createKit = function ( data ) {
        return this.callApi('POST', this.kitUrl, data);
    };

    this.updateKit = function ( id, data) {
        return this.callApi('PUT', this.kitUrl + id, data);
    };

    this.deleteKit = function ( id ) {
        return this.callApi('DELETE', this.kitUrl + id);
    };

    this.getActorList = function() {
        return this.callApi('GET', this.actorListUrl);
    };

    this.searchCatalog = function(searchString) {
        var data = {"search_term": searchString};
        return this.callApi('GET', this.searchCatalogUrl, data, '');
    }

    this.getCatalogItemFields = function ( id ) {
        return this.callApi('GET', this.catalogItemFields, {id: id});
    };

    this.getLocation = function(searchString) {
        var self = this;
        return self.callApi('GET', self.locationUrl, 'q='+ searchString, '').then(function(response) {
            var results = [];
            response.locations.forEach(function(location) {
                if(location.name.toLowerCase().indexOf(searchString) > -1) {
                    results.push({
                        id: location.id,
                        value: location.name
                    });
                }
            });
            return {results: results};
        });
    }

    this.searchLookupField = function(searchString, field) {
        function fieldsValuesForCondition(feed_json) {
			var lookupFieldCondition = feed_json.field_options.conditions;
			if(typeof lookupFieldCondition === 'string'){
				lookupFieldCondition = JSON.parse(lookupFieldCondition);
			}
			var level, fields = [], fieldValueHash = {};
			if(lookupFieldCondition !== undefined && lookupFieldCondition.requester && lookupFieldCondition.agent){
				fields = lookupFieldCondition.agent.filter(function(x){return x.parent_value === "item_fields"});
				fields.concat(lookupFieldCondition.requester.filter(function(x){return x.parent_value === "item_fields"}));
				fields.each(function(field){
					fieldValueHash[field.value] = jQuery("[name ='" + field.value + "']").val();
					if(field.nested_rules !== undefined){
						level = 1;
						field.nested_rules.each(function(nf){
							fieldValueHash[nf.name] = jQuery("[name ='" + field.value + "']").val();
						})	
					}
				  });
			}
			return fieldValueHash;
		}
        var data = {
            q: searchString,
            module: 'employee_onboarding',
            field_name: field.name,
            item_id: 1,
            field_hash: fieldsValuesForCondition(field) 
        };
        if(field.field_options.data_source == 1)
            return this.getLocation(searchString);
        else 
            return this.callApi('GET', this.lookupSearchUrl, data, '');
    }

    this.callApi = function (type, url, data , prefix) {

        if(type != "GET") data = stringify(data);
        prefix = (prefix === undefined) ? this.prefix : prefix;
        return jQuery.ajax({
            type: type,
            contentType: 'application/json; charset=utf-8',
            url: prefix + url,
            data: data//data || {}
        });

        function stringify(data){
            var str = JSON.stringify(data);
            return str;
        }
    };

}
